import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_widgets.dart';

/// One garment shown on a fan card.
class FanPiece {
  const FanPiece({required this.label, this.image = '', this.isWatch = false});

  final String label;
  final String image;
  final bool isWatch;
}

/// One outfit (several garments) shown as a playing card.
class FanLook {
  const FanLook({
    required this.id,
    required this.name,
    required this.match,
    required this.pieces,
  });

  final String id;
  final String name;
  final int match;
  final List<FanPiece> pieces;
}

/// Several outfits as playing cards fanned along an arc. Swipe or tap a side
/// card to bring it forward, tap the front card to open it, tap the heart to
/// favourite it (the stylist learns the style).
class OutfitFan extends StatefulWidget {
  const OutfitFan({
    super.key,
    required this.looks,
    required this.onOpen,
    this.onFavourite,
    this.big = false,
  });

  final bool big;
  final List<FanLook> looks;
  final ValueChanged<int> onOpen;
  final void Function(FanLook look, bool favourite)? onFavourite;

  @override
  State<OutfitFan> createState() => _OutfitFanState();
}

class _OutfitFanState extends State<OutfitFan>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
    vsync: this,
    lowerBound: -100,
    upperBound: 100,
    value: 0,
  );
  final Set<String> _fav = {};
  bool _learned = false;
  int _target = 0;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  int get _count => widget.looks.length;

  void _goTo(int i) {
    _target = i.clamp(0, _count - 1);
    _ctl.animateTo(
      _target.toDouble(),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _toggleFav(FanLook look) {
    setState(() {
      final on = _fav.add(look.id);
      if (!on) _fav.remove(look.id);
      _learned = on;
    });
    widget.onFavourite?.call(look, _fav.contains(look.id));
    if (_learned) {
      Future<void>.delayed(const Duration(milliseconds: 2400), () {
        if (mounted) setState(() => _learned = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_count == 0) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, c) {
        final cardW = math.min(c.maxWidth * (widget.big ? 0.74 : 0.58), widget.big ? 290.0 : 230.0);
        final cardH = math.min(c.maxHeight - 56, cardW * (widget.big ? 1.42 : 1.28));
        final pivotY = cardH * 2.1;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) {
            _ctl.stop();
            _ctl.value = (_ctl.value - d.delta.dx / (cardW * 0.55)).clamp(
              0.0,
              _count - 1.0,
            );
          },
          onHorizontalDragEnd: (d) {
            final v = -(d.primaryVelocity ?? 0) / 900;
            _goTo((_ctl.value + v).round());
          },
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              AnimatedBuilder(
                animation: _ctl,
                builder: (context, _) {
                  final pos = _ctl.value;
                  final order = List<int>.generate(_count, (i) => i)
                    ..sort(
                      (a, b) => (b - pos).abs().compareTo((a - pos).abs()),
                    );
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final i in order)
                        _positioned(i, pos, c.maxWidth, cardW, cardH, pivotY),
                    ],
                  );
                },
              ),
              Positioned(
                bottom: 6,
                left: 0,
                right: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: _learned
                          ? Container(
                              key: const ValueKey('learn'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                gradient: AppColors.brand,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Got it. Learning your style',
                                style: AppText.label.copyWith(
                                  color: AppColors.onPrimary,
                                ),
                              ),
                            )
                          : AnimatedBuilder(
                              key: const ValueKey('dots'),
                              animation: _ctl,
                              builder: (context, _) => Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (var i = 0; i < _count; i++)
                                    Container(
                                      width: (i - _ctl.value).abs() < 0.5
                                          ? 20
                                          : 6,
                                      height: 5,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: (i - _ctl.value).abs() < 0.5
                                            ? AppColors.primaryLight
                                            : AppColors.border,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _positioned(
    int i,
    double pos,
    double maxW,
    double cardW,
    double cardH,
    double pivotY,
  ) {
    final d = (i - pos).clamp(-3.0, 3.0);
    final angle = d * 0.17;
    final look = widget.looks[i];
    final front = (i - pos).abs() < 0.5;
    return Positioned(
      left: (maxW - cardW) / 2,
      top: 12,
      width: cardW,
      height: cardH,
      child: Transform(
        alignment: Alignment.topLeft,
        transform: Matrix4.identity()
          ..translateByDouble(cardW / 2, pivotY, 0, 1)
          ..rotateZ(angle)
          ..translateByDouble(-cardW / 2, -pivotY, 0, 1),
        child: Opacity(
          opacity: (1 - (d.abs() - 1.6).clamp(0.0, 1.0) * 0.8),
          child: GestureDetector(
            onTap: () => front ? widget.onOpen(i) : _goTo(i),
            child: _FanCard(
              look: look,
              favourite: _fav.contains(look.id),
              onHeart: () => _toggleFav(look),
              dim: ((d.abs()) * 0.12).clamp(0.0, 0.4),
            ),
          ),
        ),
      ),
    );
  }
}

/// The 5-piece board: big first piece on the left, the rest stacked right.
class OutfitMosaic extends StatelessWidget {
  const OutfitMosaic({super.key, required this.pieces, this.gap = 5, this.radius = 10});

  final List<FanPiece> pieces;
  final double gap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    Widget tile(int i) => i < pieces.length
        ? _PieceTile(piece: pieces[i], radius: radius)
        : const SizedBox.shrink();
    // The board must never show empty slots: 1 piece fills the frame,
    // 2 split it evenly, 3 get one large tile plus a stacked pair.
    if (pieces.isEmpty) return const SizedBox.shrink();
    if (pieces.length == 1) return tile(0);
    if (pieces.length == 2) {
      return Row(
        children: [
          Expanded(child: tile(0)),
          SizedBox(width: gap),
          Expanded(child: tile(1)),
        ],
      );
    }
    if (pieces.length == 3) {
      return Row(
        children: [
          Expanded(flex: 46, child: tile(0)),
          SizedBox(width: gap),
          Expanded(
            flex: 54,
            child: Column(
              children: [
                Expanded(child: tile(1)),
                SizedBox(height: gap),
                Expanded(child: tile(2)),
              ],
            ),
          ),
        ],
      );
    }
    // 4 pieces: one large tile plus a stack of three. (The old layout always
    // reserved a fifth slot, so a 4-piece look showed an empty tile.)
    if (pieces.length == 4) {
      return Row(
        children: [
          Expanded(flex: 46, child: tile(0)),
          SizedBox(width: gap),
          Expanded(
            flex: 54,
            child: Column(
              children: [
                Expanded(child: tile(1)),
                SizedBox(height: gap),
                Expanded(child: tile(2)),
                SizedBox(height: gap),
                Expanded(child: tile(3)),
              ],
            ),
          ),
        ],
      );
    }
    // 6 or more pieces: two even columns of three (the 6th piece used to be
    // dropped silently).
    if (pieces.length >= 6) {
      Widget column(List<int> idx) => Expanded(
            child: Column(
              children: [
                for (var k = 0; k < idx.length; k++) ...[
                  if (k > 0) SizedBox(height: gap),
                  Expanded(child: tile(idx[k])),
                ],
              ],
            ),
          );
      return Row(
        children: [
          column(const [0, 1, 2]),
          SizedBox(width: gap),
          column(const [3, 4, 5]),
        ],
      );
    }
    // 5 pieces.
    return Row(
      children: [
        Expanded(flex: 46, child: tile(0)),
        SizedBox(width: gap),
        Expanded(
          flex: 54,
          child: Column(
            children: [
              Expanded(child: tile(1)),
              SizedBox(height: gap),
              Expanded(
                child: Row(
                  children: [
                    Expanded(child: tile(2)),
                    SizedBox(width: gap),
                    Expanded(child: tile(3)),
                  ],
                ),
              ),
              SizedBox(height: gap),
              Expanded(child: tile(4)),
            ],
          ),
        ),
      ],
    );
  }
}

class _FanCard extends StatelessWidget {
  const _FanCard({
    required this.look,
    required this.favourite,
    required this.onHeart,
    required this.dim,
  });

  final FanLook look;
  final bool favourite;
  final VoidCallback onHeart;
  final double dim;

  @override
  Widget build(BuildContext context) {
    final p = look.pieces;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: const Color(0xFFF7F3EC),
        boxShadow: const [
          BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 12)),
        ],
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(9),
            child: Column(
              children: [
                Expanded(child: OutfitMosaic(pieces: p)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            look.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.cardTitle.copyWith(
                              color: AppColors.onPrimary,
                            ),
                          ),
                          Text(
                            '${p.length} pieces · ${look.match}% match',
                            style: AppText.caption.copyWith(
                              color: const Color(0xFF7C879B),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: onHeart,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: favourite
                              ? AppColors.primary
                              : const Color(0x1A21190C),
                        ),
                        child: Icon(
                          favourite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 18,
                          color: favourite
                              ? Colors.white
                              : AppColors.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (dim > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    color: const Color(0xFF070A12).withValues(alpha: dim),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PieceTile extends StatelessWidget {
  const _PieceTile({required this.piece, this.radius = 10, this.contain = false});

  final FanPiece piece;
  final double radius;
  final bool contain;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: piece.isWatch || piece.image.isEmpty
          ? Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFE9DCD0), Color(0xFFD6C5BA)],
                ),
              ),
              child: Center(
                child: piece.isWatch
                    ? const SizedBox.square(
                        dimension: 40,
                        child: CustomPaint(painter: _WatchPainter()),
                      )
                    : Text(piece.label, style: AppText.caption),
              ),
            )
          : contain
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    ImageFiltered(
                      imageFilter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16, tileMode: TileMode.mirror),
                      child: SizedBox.expand(child: SwPhoto(path: piece.image)),
                    ),
                    ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (r) => const LinearGradient(
                        colors: [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
                        stops: [0.15, 0.3, 0.7, 0.85],
                      ).createShader(r),
                      child: SwPhoto(path: piece.image, fit: BoxFit.contain),
                    ),
                  ],
                )
              : SizedBox.expand(child: SwPhoto(path: piece.image)),
    );
  }
}

class _WatchPainter extends CustomPainter {
  const _WatchPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final strap = Paint()..color = const Color(0xFF4A5878);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: s.width * .3, height: s.height),
        const Radius.circular(5),
      ),
      strap,
    );
    canvas.drawCircle(c, s.width * .3, Paint()..color = const Color(0xFFF7F3EC));
    canvas.drawCircle(
      c,
      s.width * .3,
      Paint()
        ..color = const Color(0xFFF6E3C0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    final hand = Paint()
      ..color = AppColors.onPrimary
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c, c.translate(0, -s.height * .2), hand);
    canvas.drawLine(c, c.translate(s.width * .12, s.height * .08), hand);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Public tile used by the stylist flow board.
class FanTile extends StatelessWidget {
  const FanTile({super.key, required this.piece, this.radius = 22, this.contain = false});

  final FanPiece piece;
  final double radius;
  final bool contain;

  @override
  Widget build(BuildContext context) => _PieceTile(piece: piece, radius: radius, contain: contain);
}
