import 'package:flutter/material.dart';

import 'package:smartwardrobe/core/theme/app_colors.dart';
import 'package:smartwardrobe/core/theme/app_typography.dart';
import '../add_clothing_shared.dart';

/// Aurora batch upload panel: progress card + grid of photos. Each photo shows
/// a scan line while the AI analyses it, then pops in its detected tags.
class BatchPanel extends StatelessWidget {
  const BatchPanel({
    super.key,
    required this.photos,
    required this.onRemove,
    required this.onRetry,
  });

  final List<Staged> photos;
  final void Function(int index) onRemove;
  final void Function(int index) onRetry;

  @override
  Widget build(BuildContext context) {
    final total = photos.length;
    final done = photos
        .where((p) => p.phase == Phase.ready || p.phase == Phase.done || p.phase == Phase.error)
        .length;
    final errors = photos.where((p) => p.phase == Phase.error).length;
    final working = photos.any((p) => p.phase == Phase.staging || p.phase == Phase.pending);
    final saving = photos.any((p) => p.phase == Phase.saving);
    final ready = photos.where((p) => p.phase == Phase.ready || p.phase == Phase.done).length;
    final progress = total == 0 ? 0.0 : done / total;
    final title = saving
        ? 'Saving to your wardrobe'
        : working
            ? 'Analysing $done of $total'
            : errors > 0
                ? '$ready ready, $errors need a look'
                : '$ready pieces ready \u2726';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            color: const Color(0x17FFFFFF),
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(a),
                    child: c,
                  ),
                ),
                child: Text(title,
                    key: ValueKey(title),
                    style: AppText.h1.copyWith(fontSize: 22, letterSpacing: -0.6)),
              ),
              const SizedBox(height: 4),
              Text(
                working
                    ? 'The AI reads colour, type, material and style, 3 photos at a time.'
                    : 'Tap a card to remove it. Saving keeps every detected tag.',
                style: AppText.caption.copyWith(fontSize: 11.5),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 8,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => Stack(children: [
                      const Positioned.fill(child: ColoredBox(color: Color(0x1FFFFFFF))),
                      Positioned(
                        left: 0, top: 0, bottom: 0,
                        child: LayoutBuilder(builder: (context, _) => const SizedBox.shrink()),
                      ),
                      Positioned.fill(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: v.clamp(0.0, 1.0),
                            heightFactor: 1,
                            child: const DecoratedBox(decoration: BoxDecoration(gradient: AppColors.brand)),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.74,
          ),
          itemCount: total,
          itemBuilder: (context, i) => _BatchTile(
            key: ObjectKey(photos[i]),
            photo: photos[i],
            index: i,
            onRemove: () => onRemove(i),
            onRetry: () => onRetry(i),
          ),
        ),
      ],
    );
  }
}

class _BatchTile extends StatefulWidget {
  const _BatchTile({
    super.key,
    required this.photo,
    required this.index,
    required this.onRemove,
    required this.onRetry,
  });

  final Staged photo;
  final int index;
  final VoidCallback onRemove;
  final VoidCallback onRetry;

  @override
  State<_BatchTile> createState() => _BatchTileState();
}

class _BatchTileState extends State<_BatchTile> with SingleTickerProviderStateMixin {
  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  Widget _image(Staged p) {
    if (p.bytes.isNotEmpty) return Image.memory(p.bytes, fit: BoxFit.cover);
    if (p.url != null && p.url!.startsWith('http')) return Image.network(p.url!, fit: BoxFit.cover);
    return const ColoredBox(color: Color(0x22FFFFFF));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.photo;
    final staging = p.phase == Phase.staging;
    if (staging && !_scan.isAnimating) _scan.repeat();
    if (!staging && _scan.isAnimating) _scan.stop();
    final ready = p.phase == Phase.ready || p.phase == Phase.done;
    final error = p.phase == Phase.error;
    final name = '${p.analysis['suggestedName'] ?? ''}';
    final cat = '${p.analysis['category'] ?? ''}';
    final delay = (widget.index.clamp(0, 9)) * 70;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 500 + delay),
      curve: Interval(delay / (500 + delay), 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 28 * (1 - t)),
          child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
        ),
      ),
      child: AnimatedBuilder(
        animation: _scan,
        builder: (context, _) {
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: staging
                    ? Color.fromRGBO(246, 227, 192, 0.5 + 0.4 * (1 - (_scan.value * 2 - 1).abs()))
                    : error
                        ? AppColors.danger
                        : const Color(0x33FFFFFF),
                width: staging ? 1.6 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _image(p),
                  if (p.phase == Phase.pending || staging)
                    const ColoredBox(color: Color(0x33140616)),
                  if (staging)
                    Align(
                      alignment: Alignment(0, -1 + 2 * Curves.easeInOut.transform(_scan.value)),
                      child: Container(
                        height: 3,
                        decoration: const BoxDecoration(
                          gradient: AppColors.brand,
                          boxShadow: [BoxShadow(color: Color(0xCCF6E3C0), blurRadius: 14, spreadRadius: 2)],
                        ),
                      ),
                    ),
                  if (error) const ColoredBox(color: Color(0x88300A12)),
                  if (ready || error)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(p.phase),
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 550),
                        curve: Curves.easeOutCubic,
                        builder: (context, t, c) => Opacity(
                          opacity: t,
                          child: Transform.translate(offset: Offset(0, 20 * (1 - t)), child: c),
                        ),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00120618), Color(0xE6120618)],
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                error ? (p.error ?? 'Failed') : (name.isEmpty ? p.filename : name),
                                maxLines: error ? 3 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.labelStrong.copyWith(fontSize: 10.5, height: 1.2, color: Colors.white),
                              ),
                              if (!error && cat.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(cat.toUpperCase(),
                                    style: const TextStyle(
                                        fontSize: 8.5,
                                        letterSpacing: 1.2,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFFF6E3C0))),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (p.phase == Phase.pending)
                    const Center(child: Text('WAITING', style: TextStyle(fontSize: 9, letterSpacing: 1.6, fontWeight: FontWeight.w800, color: Colors.white70))),
                  if (ready)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey('ok${p.phase}'),
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.elasticOut,
                        builder: (context, t, c) => Transform.scale(scale: t, child: c),
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.brand),
                          child: const Icon(Icons.check_rounded, size: 15, color: AppColors.onPrimary),
                        ),
                      ),
                    ),
                  if (error)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: GestureDetector(
                        onTap: widget.onRetry,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xCC000000)),
                          child: const Icon(Icons.refresh_rounded, size: 16, color: Colors.white),
                        ),
                      ),
                    ),
                  if (p.phase != Phase.saving && p.phase != Phase.done)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: GestureDetector(
                        onTap: widget.onRemove,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x99000000)),
                          child: const Icon(Icons.close_rounded, size: 13, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
