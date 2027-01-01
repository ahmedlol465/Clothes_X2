import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/app_state.dart';
import 'outfit_fan.dart';

/// The Aurora stylist board: glass box, five pieces that pop in one by one,
/// caption + "Wear it", swipe sideways for the next look, swap animation.
class FlowBoard extends StatefulWidget {
  const FlowBoard({
    super.key,
    required this.looks,
    required this.onOpen,
    required this.onWear,
    this.onFavourite,
    this.onIndex,
    this.busy = false,
  });

  final bool busy;

  final VoidCallback? onIndex;

  final List<FanLook> looks;
  final ValueChanged<int> onOpen;
  final ValueChanged<FanLook> onWear;
  final void Function(FanLook look, bool favourite)? onFavourite;

  @override
  State<FlowBoard> createState() => FlowBoardState();
}

class FlowBoardState extends State<FlowBoard> with TickerProviderStateMixin {
  int _index = 0;
  int _dir = 1;
  final Set<String> _fav = {};
  final Map<String, Map<int, FanPiece>> _swaps = {};

  /// Looks whose pieces were swapped here. The match score belongs to the set
  /// the engine scored, so it is no longer shown once a piece is replaced.
  final Set<String> _swapped = {};
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  late final AnimationController _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didUpdateWidget(covariant FlowBoard old) {
    super.didUpdateWidget(old);
    if (widget.busy && !old.busy) {
      _shine.repeat();
    } else if (!widget.busy && old.busy) {
      _shine.stop();
      _shine.value = 0;
    }
  }

  @override
  void dispose() {
    _shine.dispose();
    _glow.dispose();
    super.dispose();
  }

  int _glowIdx = 2;
  String _lastLabel = '';
  final Map<String, int> _cycle = {};

  FanLook get look => widget.looks[_index.clamp(0, widget.looks.length - 1)];

  /// True when the pieces on the board no longer match the scored outfit.
  bool get lookIsCustom => _swapped.contains(look.id);

  List<FanPiece> get _pieces {
    final l = look;
    final sw = _swaps[l.id] ?? const {};
    return [for (var i = 0; i < l.pieces.length; i++) sw[i] ?? l.pieces[i]];
  }

  /// 0 outer, 1 top, 2 bottom, 3 shoes, 4 accessory, 5 other.
  int _kind(String name, String category) {
    final t = '${category.toLowerCase()} ${name.toLowerCase()}';
    bool has(List<String> w) => w.any(t.contains);
    if (has(['watch', 'belt', 'scarf', 'sunglass', 'hat', 'tie', 'bag', 'accessor'])) return 4;
    if (has(['shoe', 'sneaker', 'loafer', 'boot'])) return 3;
    if (has(['blazer', 'jacket', 'coat', 'outer'])) return 0;
    if (has(['jean', 'chino', 'pant', 'trouser', 'denim', 'short', 'skirt', 'bottom'])) return 2;
    if (has(['shirt', 'tee', 'sweater', 'top', 'polo'])) return 1;
    return 5;
  }

  int _shineIdx(List<FanPiece> p) => [for (var i = 0; i < p.length; i++) _kind(p[i].label, '')].indexOf(2);

  /// Swap one piece for the next item of the same kind from the wardrobe.
  String? swap(int idx) {
    final cur = _pieces;
    if (idx >= cur.length) return null;
    final kind = _kind(cur[idx].label, '');
    if (kind == 4 || kind == 5) return null;
    final alts = [
      for (final w in AppState.instance.wardrobe)
        if (_kind(w.name, w.category) == kind && w.name != cur[idx].label)
          FanPiece(label: w.name, image: w.image),
    ];
    // Nothing of that kind left in the wardrobe: say so instead of dropping in
    // a bundled stand-in garment.
    if (alts.isEmpty) return null;
    final key = '${look.id}-$idx';
    final n = _cycle[key] = (_cycle[key] ?? -1) + 1;
    final alt = alts[n % alts.length];
    setState(() {
      (_swaps[look.id] ??= {})[idx] = alt;
      _swapped.add(look.id);
      _glowIdx = idx;
      _lastLabel = alt.label;
    });
    _glow.forward(from: 0);
    return alt.label;
  }

  /// Chat-driven outfit change (v4.2): replace the look on display with a
  /// fresh one from the backend, so the card visibly becomes what the
  /// stylist just promised. The parent's list and this widget share the same
  /// List object, so replacing in place updates both.
  void showLook(FanLook next) {
    if (widget.looks.isEmpty) return;
    final i = _index.clamp(0, widget.looks.length - 1);
    setState(() {
      widget.looks[i] = next;
      _glowIdx = -1;
      _lastLabel = '';
    });
  }

  /// Chat helper: swap the first piece of a kind (2 bottom, 3 shoes...).
  String? swapKind(int kind) {
    final p = _pieces;
    final i = [for (var i = 0; i < p.length; i++) _kind(p[i].label, '')].indexOf(kind);
    return i < 0 ? null : swap(i);
  }

  void _go(int d) {
    final n = (_index + d).clamp(0, widget.looks.length - 1);
    if (n == _index) return;
    setState(() {
      _dir = d;
      _index = n;
      _lastLabel = '';
      _glowIdx = -1;
    });
    widget.onIndex?.call();
  }

  Widget _pop(int order, Widget child, {Object? k}) {
    return TweenAnimationBuilder<double>(
      key: ValueKey('${look.id}-$order-${k ?? ''}'),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 520 + order * 140),
      curve: Interval(order * 140 / (520 + order * 140), 1, curve: Curves.easeOutBack),
      builder: (context, t, c) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 30 * (1 - t)),
          child: Transform.scale(scale: 0.9 + 0.1 * t, child: c),
        ),
      ),
      child: child,
    );
  }

  Widget _tile(FanPiece p, String tag, int idx, int shine) {
    return AnimatedBuilder(
      animation: Listenable.merge([_glow, _shine]),
      builder: (context, child) {
        final g = idx == _glowIdx ? math.sin(math.pi * _glow.value.clamp(0.0, 1.0)) : 0.0;
        final sh = (idx == shine && _shine.isAnimating)
            ? _shine.value
            : (idx == _glowIdx && _glow.isAnimating ? (_glow.value * 1.4 - 0.2) : -1.0);
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              const BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 8)),
              if (g > 0.01) BoxShadow(color: Color.fromRGBO(246, 227, 192, 0.65 * g), spreadRadius: 6 * g, blurRadius: 14 * g),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              fit: StackFit.expand,
              children: [
                child!,
                if (sh >= 0 && sh <= 1.2)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: FractionallySizedBox(
                        alignment: Alignment(-1.6 + 3.6 * sh, 0),
                        widthFactor: 0.35,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0x00FFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          FanTile(piece: p, radius: 22, contain: true),
          Positioned(
            left: 10,
            bottom: 6,
            child: Text(tag.toUpperCase(),
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: Color(0xFF3A3F4B),
                )),
          ),
        ],
      ),
    );
  }

  Widget _cell(int idx, List<FanPiece> p) {
    final tappable = const {0, 1, 2, 3}.contains(_kind(p[idx].label, ''));
    final tag = p[idx].label.length > 14 ? p[idx].label.substring(0, 13) : p[idx].label;
    final label = p[idx].label;
    final keyed = ValueKey('$idx-$label');
    Widget w = AnimatedSwitcher(
      duration: const Duration(milliseconds: 900),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (c, a) {
        final incoming = c.key == keyed;
        if (incoming) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: a, curve: const Interval(0, 0.6)),
            child: SlideTransition(
              position: Tween(begin: const Offset(-0.5, 0), end: Offset.zero).animate(a),
              child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(a), child: c),
            ),
          );
        }
        return FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0.5, 0), end: Offset.zero).animate(a),
            child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: c),
          ),
        );
      },
      layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, if (cur != null) cur]),
      child: KeyedSubtree(
        key: keyed,
        child: _pop(idx, _tile(p[idx], tag, idx, _shineIdx(p)), k: label),
      ),
    );
    if (tappable) w = _Bounce(onTap: () => swap(idx), child: w);
    return w;
  }

  Widget _caption(List<FanPiece> p, {bool wide = false}) {
    final fav = _fav.contains(look.id);
    return _pop(
      9,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 0, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: () => widget.onOpen(_index),
                          child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 500),
                          transitionBuilder: (c, a) => FadeTransition(
                            opacity: a,
                            child: SlideTransition(
                              position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(a),
                              child: c,
                            ),
                          ),
                          child: Text(
                            '${p.length} pieces\n${(_lastLabel.isEmpty ? p[_shineIdx(p) < 0 ? 0 : _shineIdx(p)].label : _lastLabel).toLowerCase()}',
                            key: ValueKey('$_lastLabel${p.length}${look.id}'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.bodyStrong.copyWith(fontSize: 13, height: 1.35),
                          ),
                        )),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _Bounce(
                              onTap: () => widget.onWear(look),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                decoration: BoxDecoration(
                                  gradient: AppColors.brand,
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Text('Wear it',
                                    style: AppText.button.copyWith(color: AppColors.onPrimary, fontSize: 12)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                setState(() => fav ? _fav.remove(look.id) : _fav.add(look.id));
                                widget.onFavourite?.call(look, !fav);
                              },
                              child: AnimatedScale(
                                scale: fav ? 1.2 : 1,
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOutBack,
                                child: Icon(fav ? Icons.favorite : Icons.favorite_border,
                                    size: 22, color: fav ? AppColors.primaryLight : Colors.white70),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
      ),
    );
  }

  Widget _board() {
    final p = _pieces;
    final n = p.length;
    if (n < 2) return OutfitMosaic(pieces: p, radius: 22, gap: 10);
    const g = SizedBox(height: 10);
    if (n >= 8) {
      final rest = [for (var i = 1; i < n; i++) i];
      final rows = <Widget>[];
      for (var i = 0; i < rest.length; i += 2) {
        rows.add(Expanded(
          child: Row(children: [
            Expanded(child: _cell(rest[i], p)),
            const SizedBox(width: 10),
            Expanded(child: i + 1 < rest.length ? _cell(rest[i + 1], p) : _caption(p)),
          ]),
        ));
        rows.add(g);
      }
      rows.removeLast();
      return Row(children: [
        Expanded(flex: 4, child: _cell(0, p)),
        const SizedBox(width: 10),
        Expanded(flex: 7, child: Column(children: rows)),
      ]);
    }
    // Full-picture grid: two columns of near-square tiles so each garment shows whole.
    final rows = <Widget>[];
    for (var i = 0; i < n; i += 2) {
      final last = i + 1 >= n;
      rows.add(Expanded(
        flex: 9,
        child: Row(children: [
          Expanded(child: _cell(i, p)),
          const SizedBox(width: 10),
          Expanded(child: last ? _caption(p) : _cell(i + 1, p)),
        ]),
      ));
      rows.add(g);
    }
    if (n.isEven) {
      rows.add(Expanded(flex: 8, child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: SizedBox(width: 200, child: _caption(p, wide: true)))));
    } else {
      rows.removeLast();
    }
    return Column(children: rows);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.looks.isEmpty) return const SizedBox.shrink();
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v < -150) _go(1);
        if (v > 150) _go(-1);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          color: const Color(0x14FFFFFF),
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Column(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 520),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: Offset(0.25 * _dir, 0), end: Offset.zero).animate(a),
                    child: c,
                  ),
                ),
                child: KeyedSubtree(key: ValueKey(look.id), child: _board()),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < widget.looks.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: i == _index ? 20 : 6,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == _index ? AppColors.primaryLight : const Color(0x40FFFFFF),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


class _Bounce extends StatefulWidget {
  const _Bounce({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_Bounce> createState() => _BounceState();
}

class _BounceState extends State<_Bounce> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.9 : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
