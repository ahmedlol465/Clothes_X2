import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/sw_screen.dart';
import '../../core/widgets/sw_widgets.dart';
import '../../data/app_state.dart';
import '../../l10n/app_localizations.dart';

/// Admin only: manage the shop catalog - search, add, edit, delete products.
/// Backed by `/admin/products` (list/create/update/delete).
class AdminProductsScreen extends StatefulWidget {
  const AdminProductsScreen({super.key});

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  final _api = AppState.instance.api;
  final _search = TextEditingController();
  bool _loading = true;
  String? _error;
  List<dynamic> _products = [];
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _api.adminProducts(q: _search.text.trim());
      if (!mounted) return;
      setState(() {
        _products = (res['products'] as List?) ?? [];
        _total = (res['total'] as num?)?.toInt() ?? _products.length;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _delete(Map<String, dynamic> product) async {
    final t = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${product['name'] ?? ''}'),
        content: Text(t.deleteProductConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.cancelWord),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.deleteWord),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await _api.adminDeleteProduct('${product['id']}');
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _openForm([Map<String, dynamic>? product]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _ProductForm(product: product),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).productSaved)),
      );
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SwScreen(
      bottomBar: Padding(
        padding: const EdgeInsets.all(Insets.lg),
        child: FilledButton.icon(
          onPressed: () => _openForm(),
          icon: const Icon(Icons.add),
          label: Text(t.addProduct),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
        ),
      ),
      child: Column(
        children: [
          SwAppBar(title: t.adminMenuProducts),
          Padding(
            padding: const EdgeInsets.all(Insets.lg),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: t.searchProducts,
                prefixIcon: const Icon(Icons.search),
              ),
              onSubmitted: (_) => _load(),
              onChanged: (_) => _load(),
            ),
          ),
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            Expanded(child: Center(child: Text(_error!)))
          else if (_products.isEmpty)
            Expanded(child: Center(child: Text(t.noProducts)))
          else
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
                children: [
                  Text('$_total', style: AppText.caption),
                  const SizedBox(height: Insets.sm),
                  for (final p in _products)
                    _productRow(Map<String, dynamic>.from(p as Map)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _productRow(Map<String, dynamic> p) {
    final sizes = (p['sizes'] as List?)?.join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.sm),
      child: SwCard(
        child: Row(
          children: [
            SwProductImage(
                image: p['imageUrl'], height: 44, width: 44, radius: Radii.sm),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${p['name'] ?? ''}',
                      style: AppText.bodyStrong,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(
                    [
                      '${p['price'] ?? ''} ${p['currency'] ?? ''}',
                      '${p['store'] ?? ''}',
                      if (sizes != null && sizes.isNotEmpty) sizes,
                      if (p['inStock'] == false) 'OUT',
                    ].join(' | '),
                    style: AppText.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: () => _openForm(p),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: () => _delete(p),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductForm extends StatefulWidget {
  const _ProductForm({this.product});

  final Map<String, dynamic>? product;

  @override
  State<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<_ProductForm> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields;
  late bool _inStock;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.product ?? const {};
    String text(String key) => p[key] == null ? '' : '${p[key]}';
    _fields = {
      'name': TextEditingController(text: text('name')),
      'category': TextEditingController(text: text('category')),
      'price': TextEditingController(text: text('price')),
      'originalPrice': TextEditingController(text: text('originalPrice')),
      'imageUrl': TextEditingController(text: text('imageUrl')),
      'store': TextEditingController(text: text('store')),
      'color': TextEditingController(text: text('color')),
      'sizes': TextEditingController(
          text: ((p['sizes'] as List?) ?? const []).join(', ')),
      'reason': TextEditingController(text: text('reason')),
    };
    _inStock = p['inStock'] != false;
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    String v(String key) => _fields[key]!.text.trim();
    final body = <String, dynamic>{
      'name': v('name'),
      'category': v('category'),
      'price': num.tryParse(v('price')) ?? 0,
      'inStock': _inStock,
      if (v('originalPrice').isNotEmpty)
        'originalPrice': num.tryParse(v('originalPrice')),
      if (v('imageUrl').isNotEmpty) 'imageUrl': v('imageUrl'),
      if (v('store').isNotEmpty) 'store': v('store'),
      if (v('color').isNotEmpty) 'color': v('color'),
      if (v('reason').isNotEmpty) 'reason': v('reason'),
      if (v('sizes').isNotEmpty)
        'sizes': [
          for (final part in v('sizes').split(','))
            if (part.trim().isNotEmpty) part.trim(),
        ],
      'currency': 'EGP',
    };
    try {
      final api = AppState.instance.api;
      final id = widget.product?['id'];
      if (id == null) {
        await api.adminCreateProduct(body);
      } else {
        await api.adminUpdateProduct('$id', body);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    Widget field(String key, String label,
        {TextInputType? keyboard, bool required = false}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: Insets.sm),
        child: TextFormField(
          controller: _fields[key],
          keyboardType: keyboard,
          decoration: InputDecoration(labelText: label),
          validator: required
              ? (value) =>
                  (value == null || value.trim().isEmpty) ? label : null
              : null,
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: Insets.gutter,
          right: Insets.gutter,
          top: Insets.gutter,
          bottom: MediaQuery.of(context).viewInsets.bottom + Insets.gutter,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.product == null ? t.addProduct : t.editProduct,
                  style: AppText.h3,
                ),
                const SizedBox(height: Insets.md),
                field('name', t.fieldName, required: true),
                field('category', t.fieldCategory, required: true),
                field('price', t.fieldPrice,
                    keyboard: TextInputType.number, required: true),
                field('originalPrice', t.fieldOriginalPrice,
                    keyboard: TextInputType.number),
                field('imageUrl', t.fieldImageUrl),
                field('store', t.fieldStore),
                field('color', t.fieldColor),
                field('sizes', t.fieldSizes),
                field('reason', t.fieldReason),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.inStockLabel),
                  value: _inStock,
                  onChanged: (v) => setState(() => _inStock = v),
                ),
                const SizedBox(height: Insets.sm),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46)),
                  child: Text(t.saveWord),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
