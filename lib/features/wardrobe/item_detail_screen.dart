import 'package:flutter/material.dart';

import '../../core/icons/sw_icon.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../data/app_state.dart';
import '../../data/controllers/wardrobe_controller.dart';
import '../../data/models.dart';
import '../shell/main_shell.dart' show navHidden;
import '../stylist/outfit_fan.dart';

/// Frame 11 - full detail view for a single garment.
///
/// Edit / Wear / Delete are wired to the backend wardrobe API (§8.3).
class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen._({
    required this.item,
    this.wardrobeController,
  });

  factory ItemDetailScreen({
    Key? key,
    required ClothingItem item,
    WardrobeController? wardrobeController,
  }) {
    return ItemDetailScreen._(
      item: item,
      wardrobeController: wardrobeController ?? AppState.instance.wardrobeController,
    );
  }

  final ClothingItem item;
  final WardrobeController? wardrobeController;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late ClothingItem _item = widget.item;
  bool _busy = false;
  late final WardrobeController _wardrobeController;

  @override
  void initState() {
    super.initState();
    _wardrobeController = widget.wardrobeController!;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Guard against a pop that lands before the first frame: writing true
      // after dispose() would leave the tab bar hidden forever.
      if (mounted) navHidden.value = true;
    });
  }

  @override
  void dispose() {
    navHidden.value = false;
    super.dispose();
  }

  List<FanPiece> _lookAround() {
    final all = AppState.instance.wardrobe;
    final out = <FanPiece>[FanPiece(label: _item.name, image: _item.image)];
    final seen = <String>{_item.category};
    for (final w in all) {
      if (seen.add(w.category)) out.add(FanPiece(label: w.name, image: w.image));
    }
    if (out.length < 5) out.add(const FanPiece(label: 'Watch', isWatch: true));
    return out.take(5).toList();
  }

  Future<void> _wearThis() async {
    final pieces = _lookAround();
    final go = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _WearSheet(item: _item, pieces: pieces),
    );
    if (go == true) await _wear();
  }

  Future<void> _wear() async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await _wardrobeController.logWear(_item);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _item = _item.copyWith(
        timesWorn: _item.timesWorn + 1,
        lastWornLabel: 'Worn today',
      );
    });
    _toast(
      context,
      ok ? 'Logged — enjoy the ${_item.name}.' : 'Backend offline — logged locally.',
    );
  }

  Future<void> _edit() async {
    final patch = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => _EditSheet(item: _item),
    );
    if (patch == null || !mounted) return;
    final ok = await _wardrobeController.update(_item.id, patch);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _item = _item.copyWith(
          name: patch['name'],
          category: patch['category'],
          color: patch['color'],
          style: patch['style'],
          material: patch['material'],
          season: patch['season'],
          formality: patch['formality'],
        );
      });
    }
    _toast(
      context,
      ok ? 'Saved changes.' : 'Backend offline — try again shortly.',
    );
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove item?'),
        content: Text('${_item.name} will be archived.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final ok = await _wardrobeController.delete(_item.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    _toast(
      context,
      ok ? 'Item removed.' : 'Backend offline — try again shortly.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final rows = <(SwIcon, String, String)>[
      (SwIcon.circleX, 'Category', item.category),
      (SwIcon.palette, 'Color', item.color),
      (SwIcon.sparkle, 'Style', item.style),
      (SwIcon.box, 'Material', item.material),
      (SwIcon.sun, 'Season', item.season),
      (SwIcon.tag, 'Formality', item.formality),
      if (item.gender != null) (SwIcon.tag, 'Gender', item.gender!),
    ];

    return SwScreen(
      scroll: true,
      bottomBar: _WearBar(busy: _busy, onEdit: _edit, onWear: _wearThis),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Hero(
            tag: 'item-${item.id}',
            image: item.image,
            title: item.name,
            subtitle: '${item.category} \u2022 ${item.color}',
            onBack: () => Navigator.of(context).pop(),
            onMore: _delete,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.gutter, Insets.lg, Insets.gutter, 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: Insets.sm,
                  runSpacing: Insets.sm,
                  children: [
                    for (final tag in [item.style, item.material.split(' ').first, item.season])
                      SwChip(label: tag, dense: true),
                  ],
                ),
                const SizedBox(height: Insets.lg),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.3,
                  children: [
                    for (final (icon, label, value) in rows) _AttributeTile(icon: icon, label: label, value: value),
                  ],
                ),
                const SizedBox(height: Insets.lg),
                if (item.analysisStatus != null) _AnalysisCard(item: item),
                if (item.analysisStatus != null) const SizedBox(height: Insets.lg),
                _UsageStats(item: item),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AttributeTile extends StatelessWidget {
  const _AttributeTile({required this.icon, required this.label, required this.value});

  final SwIcon icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0x17FFFFFF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x2EFFFFFF)),
      ),
      child: Row(
        children: [
          SwIconView(icon, size: 17, color: AppColors.primaryLight),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(), style: AppText.caption.copyWith(fontSize: 9.5, letterSpacing: 1.4)),
                const SizedBox(height: 2),
                Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(fontSize: 13.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Always-visible bottom bar: Edit + gradient "Wear this".
class _WearBar extends StatelessWidget {
  const _WearBar({required this.busy, required this.onEdit, required this.onWear});

  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onWear;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xEB0E1422),
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: const Color(0x38FFFFFF)),
            boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 26, offset: Offset(0, 10))],
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: onEdit,
                child: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x1FFFFFFF),
                    border: Border.all(color: const Color(0x38FFFFFF)),
                  ),
                  child: const SwIconView(SwIcon.sparkle, size: 20, color: Colors.white),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: busy ? null : onWear,
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(gradient: AppColors.brand, borderRadius: BorderRadius.circular(30)),
                    child: Text('Wear this \u2726', style: AppText.button.copyWith(color: AppColors.onPrimary, fontSize: 16)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sheet showing the full look built around this piece.
class _WearSheet extends StatelessWidget {
  const _WearSheet({required this.item, required this.pieces});

  final ClothingItem item;
  final List<FanPiece> pieces;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFA0B101C),
        borderRadius: BorderRadius.circular(36),
        border: Border.all(color: const Color(0x38FFFFFF)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 16),
          Text('Wear this', style: AppText.h1.copyWith(fontSize: 30, letterSpacing: -1)),
          const SizedBox(height: 4),
          Text('Built around your ${item.name} \u2022 94% match', style: AppText.caption),
          const SizedBox(height: 16),
          SizedBox(height: 300, child: OutfitMosaic(pieces: pieces, radius: 20, gap: 8)),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(true),
            child: Container(
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(gradient: AppColors.brand, borderRadius: BorderRadius.circular(30)),
              child: Text('Wear this look', style: AppText.button.copyWith(color: AppColors.onPrimary, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet with editable attribute fields.
class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.item});

  final ClothingItem item;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _controllers = <String, TextEditingController>{
    'name': TextEditingController(text: widget.item.name),
    'category': TextEditingController(text: widget.item.category),
    'color': TextEditingController(text: widget.item.color),
    'style': TextEditingController(text: widget.item.style),
    'material': TextEditingController(text: widget.item.material),
    'season': TextEditingController(text: widget.item.season),
    'formality': TextEditingController(text: widget.item.formality),
  };

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: Insets.xl,
        right: Insets.xl,
        top: Insets.xl,
        bottom: MediaQuery.of(context).viewInsets.bottom + Insets.xl,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Edit item', style: AppText.h4),
            const SizedBox(height: Insets.lg),
            for (final entry in _controllers.entries) ...[
              SwField(label: entry.key, controller: entry.value),
              const SizedBox(height: Insets.md),
            ],
            const SizedBox(height: Insets.md),
            SwButton(
              label: 'Save changes',
              onTap: () => Navigator.of(context).pop(
                {for (final e in _controllers.entries) e.key: e.value.text},
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Edge to edge product photo with floating back and overflow actions.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.tag,
    required this.image,
    required this.title,
    required this.subtitle,
    required this.onBack,
    required this.onMore,
  });

  final String tag;
  final String image;
  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final photo = image.startsWith('http://') || image.startsWith('https://')
        ? Image.network(
            image,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) =>
                const ColoredBox(color: AppColors.tint),
          )
        : Image.asset(image, fit: BoxFit.cover);
    return SizedBox(
      height: 420,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
            child: Stack(fit: StackFit.expand, children: [
              photo,
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xCC12081C)],
                  ),
                ),
              ),
            ]),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(subtitle.toUpperCase(), style: AppText.overline.copyWith(color: Colors.white70, letterSpacing: 2)),
                const SizedBox(height: 4),
                Text(title, style: AppText.h1.copyWith(fontSize: 34, height: 1.05, letterSpacing: -1, color: Colors.white)),
              ],
            ),
          ),
          Positioned(
            top: Insets.md,
            left: Insets.lg,
            child: SwIconButton(
              icon: SwIconButtonKind.back,
              onTap: onBack,
              background: AppColors.surface.withValues(alpha: 0.78),
            ),
          ),
          Positioned(
            top: Insets.md,
            right: Insets.lg,
            child: SwIconButton(
              icon: SwIconButtonKind.more,
              onTap: onMore,
              background: AppColors.surface.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two usage statistics shown at the bottom of the detail screen.
class _UsageStats extends StatelessWidget {
  const _UsageStats({required this.item});

  final ClothingItem item;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SwCard(
            padding: const EdgeInsets.all(Insets.md),
            child: Row(
              children: [
                const SwIconView(
                  SwIcon.layers,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Used in ${item.timesWorn ~/ 4} outfits',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.labelStrong.copyWith(fontSize: 11),
                      ),
                      Text('Versatile piece', style: AppText.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: Insets.md),
        Expanded(
          child: SwCard(
            padding: const EdgeInsets.all(Insets.md),
            child: Row(
              children: [
                const SwIconView(
                  SwIcon.calendar,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.lastWornLabel ?? 'Recently worn',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.labelStrong.copyWith(fontSize: 11),
                      ),
                      Text('Regular rotation', style: AppText.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The AI analysis provenance for a garment: how each tag was decided, how
/// confident the model was, and whether the gate rejected the photo.
///
/// Shown only when the backend actually analyzed the item — mock/demo items
/// carry no analysis and skip this card entirely.
class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({required this.item});

  final ClothingItem item;

  Color _statusColor(String? status) {
    switch (status) {
      case 'analyzed':
        return AppColors.success;
      case 'rejected':
        return AppColors.danger;
      case 'uncertain':
      case 'filename':
        return AppColors.sun;
      case 'heuristic':
        return AppColors.neutral;
      default:
        return AppColors.textTertiary;
    }
  }

  String _statusTitle(String? status) {
    switch (status) {
      case 'analyzed':
        return 'AI analysis';
      case 'rejected':
        return 'Rejected by the AI gate';
      case 'uncertain':
        return 'Low-confidence analysis';
      case 'filename':
        return 'Unverified (file-name guess)';
      case 'heuristic':
        return 'Offline heuristic';
      default:
        return 'AI analysis';
    }
  }

  String _sourceLabel(String source) {
    switch (source) {
      case 'clothing-vision':
        return 'Clothing vision';
      case 'clothing-vision+gemini':
        return 'Clothing vision + Gemini';
      case 'filename':
        return 'File name (unverified)';
      case 'heuristic':
        return 'Offline heuristic';
      default:
        return source;
    }
  }

  String _formatDate(DateTime at) {
    final local = at.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final status = item.analysisStatus;
    final color = _statusColor(status);
    final chips = <Widget>[
      Container(
        padding: const EdgeInsets.symmetric(horizontal: Insets.sm, vertical: 3),
        decoration: BoxDecoration(color: color, borderRadius: Radii.pillRadius),
        child: Text(
          '${status?[0].toUpperCase()}${status?.substring(1)}',
          style: AppText.overline.copyWith(color: Colors.white, fontSize: 8),
        ),
      ),
      const SizedBox(width: Insets.md),
      Expanded(
        child: Text(
          item.analysisStatusLabel ?? _statusTitle(status),
          style: AppText.bodyStrong.copyWith(color: AppColors.textPrimary),
        ),
      ),
      if (item.analysisConfidence != null)
        Text(
          '${(item.analysisConfidence! * 100).round()}%',
          style: AppText.bodyStrong.copyWith(color: color, fontSize: 14),
        ),
    ];

    final rows = <Widget>[];
    if (item.analysisSource != null) {
      rows.add(_AnalysisRow(
        icon: SwIcon.circleInfo,
        label: 'Analyzed by',
        value: _sourceLabel(item.analysisSource!),
      ));
    }
    if (item.analysisConfidence != null) {
      rows.add(_AnalysisRow(
        icon: SwIcon.circleInfo,
        label: 'Confidence',
        value: '${(item.analysisConfidence! * 100).round()}%',
      ));
    }
    if (item.analyzedAt != null) {
      rows.add(_AnalysisRow(
        icon: SwIcon.clock,
        label: 'Analyzed at',
        value: _formatDate(item.analyzedAt!),
      ));
    }
    if (item.uncertainAttributesList.isNotEmpty) {
      rows.add(_AnalysisRow(
        icon: SwIcon.alert,
        label: 'Verify these tags',
        value: item.uncertainAttributesList.join(', '),
      ));
    }
    if (item.pattern != 'Plain') {
      rows.add(_AnalysisRow(
        icon: SwIcon.layers,
        label: 'Pattern',
        value: item.pattern,
      ));
    }

    return SwCard(
      color: color.withValues(alpha: 0.10),
      border: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: chips),
          const SizedBox(height: Insets.md),
          if (item.analysisRejected) ...[
            SwBanner(
              title: 'Not accepted as clothing',
              message:
                  item.analysisRaw?['error'] ??
                  'The vision gate did not detect this as a garment, so its tags are not verified.',
              tone: SwBannerTone.warning,
              icon: SwIcon.alert,
            ),
            const SizedBox(height: Insets.md),
          ],
          for (final row in rows) ...[
            row,
            if (rows.indexOf(row) < rows.length - 1) const SizedBox(height: Insets.sm),
          ],
        ],
      ),
    );
  }
}

class _AnalysisRow extends StatelessWidget {
  const _AnalysisRow({required this.icon, required this.label, required this.value});

  final SwIcon icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwIconView(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: Insets.sm),
        Expanded(
          child: Text(label, style: AppText.label.copyWith(fontSize: 11)),
        ),
        Flexible(
          child: Text(
            value,
            style: AppText.body.copyWith(fontSize: 12),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

void _toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
