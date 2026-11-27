import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/product_model.dart';
import '../providers/product_provider.dart';

/// Halaman formulir reusable untuk menambah atau mengedit data barang.
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.product});

  /// Jika `null`, halaman berjalan dalam mode **Tambah Barang**.
  /// Jika terisi, halaman berjalan dalam mode **Edit Barang**.
  final Product? product;

  bool get isEditMode => product != null;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _skuController;
  late final TextEditingController _nameController;
  late final TextEditingController _categoryController;
  late final TextEditingController _priceController;
  late final TextEditingController _stockController;

  bool _hasAttemptedSubmit = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _skuController = TextEditingController(text: product?.sku ?? '');
    _nameController = TextEditingController(text: product?.name ?? '');
    _categoryController = TextEditingController(text: product?.category ?? '');
    _priceController = TextEditingController(
      text: product != null ? _formatInitialPrice(product.price) : '',
    );
    _stockController = TextEditingController(
      text: product != null ? product.stock.toString() : '',
    );
  }

  @override
  void dispose() {
    _skuController.dispose();
    _nameController.dispose();
    _categoryController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  String _formatInitialPrice(double price) {
    if (price == price.truncateToDouble()) {
      return price.toInt().toString();
    }
    return price.toString();
  }

  String? _validateRequired(String? value, String fieldLabel) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldLabel wajib diisi.';
    }
    return null;
  }

  String? _validatePrice(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Harga wajib diisi.';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null || !parsed.isFinite) {
      return 'Harga harus berupa angka yang valid.';
    }
    if (parsed < 0) {
      return 'Harga tidak boleh negatif.';
    }
    return null;
  }

  String? _validateStock(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Stok wajib diisi.';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return 'Stok harus berupa bilangan bulat.';
    }
    if (parsed < 0) {
      return 'Stok tidak boleh kurang dari 0.';
    }
    return null;
  }

  Future<void> _handleSubmit() async {
    final provider = context.read<ProductProvider>();
    if (provider.isSubmitting) return;

    FocusScope.of(context).unfocus();

    if (!_hasAttemptedSubmit) {
      setState(() {
        _hasAttemptedSubmit = true;
      });
    }

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final normalizedSku = _skuController.text.trim().toUpperCase();
    final normalizedName = _nameController.text.trim();
    final normalizedCategory = _categoryController.text.trim();
    final parsedPrice = double.parse(_priceController.text.trim());
    final parsedStock = int.parse(_stockController.text.trim());

    final payload = widget.isEditMode
        ? widget.product!.copyWith(
            sku: normalizedSku,
            name: normalizedName,
            category: normalizedCategory,
            price: parsedPrice,
            stock: parsedStock,
          )
        : Product(
            sku: normalizedSku,
            name: normalizedName,
            category: normalizedCategory,
            price: parsedPrice,
            stock: parsedStock,
          );

    final errorMessage = widget.isEditMode
        ? await provider.updateProduct(payload)
        : await provider.addProduct(payload);

    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    if (errorMessage != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    final successMessage = widget.isEditMode
        ? 'Perubahan "${payload.name}" berhasil disimpan.'
        : 'Barang "${payload.name}" berhasil ditambahkan.';

    messenger.showSnackBar(
      SnackBar(
        content: Text(successMessage),
        backgroundColor: AppTheme.success,
      ),
    );

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting =
        context.select<ProductProvider, bool>((provider) => provider.isSubmitting);
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: !isSubmitting,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.isEditMode ? 'Edit Barang' : 'Tambah Barang'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              autovalidateMode: _hasAttemptedSubmit
                  ? AutovalidateMode.onUserInteraction
                  : AutovalidateMode.disabled,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Informasi Barang',
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.isEditMode
                                ? 'Perbarui detail barang inventaris di bawah ini.'
                                : 'Lengkapi identitas barang untuk dicatat ke inventaris gudang.',
                            style: textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            key: const Key('product_form_sku_field'),
                            controller: _skuController,
                            enabled: !isSubmitting,
                            textCapitalization: TextCapitalization.characters,
                            textInputAction: TextInputAction.next,
                            inputFormatters: <TextInputFormatter>[
                              _UpperCaseTextFormatter(),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'SKU',
                              hintText: 'Contoh: SKU-KB-001',
                              helperText: 'Otomatis diubah menjadi huruf kapital',
                              prefixIcon: Icon(Icons.qr_code_2_rounded),
                            ),
                            validator: (value) =>
                                _validateRequired(value, 'SKU'),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            key: const Key('product_form_name_field'),
                            controller: _nameController,
                            enabled: !isSubmitting,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Nama Barang',
                              hintText: 'Contoh: Keyboard Mechanical',
                              prefixIcon: Icon(Icons.inventory_2_outlined),
                            ),
                            validator: (value) =>
                                _validateRequired(value, 'Nama barang'),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            key: const Key('product_form_category_field'),
                            controller: _categoryController,
                            enabled: !isSubmitting,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Kategori',
                              hintText: 'Contoh: Aksesoris, Display',
                              prefixIcon: Icon(Icons.category_outlined),
                            ),
                            validator: (value) =>
                                _validateRequired(value, 'Kategori'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Harga & Stok',
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            key: const Key('product_form_price_field'),
                            controller: _priceController,
                            enabled: !isSubmitting,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Harga (Rp)',
                              hintText: 'Contoh: 650000',
                              prefixText: 'Rp ',
                              prefixIcon: Icon(Icons.payments_outlined),
                            ),
                            validator: _validatePrice,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            key: const Key('product_form_stock_field'),
                            controller: _stockController,
                            enabled: !isSubmitting,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _handleSubmit(),
                            decoration: const InputDecoration(
                              labelText: 'Stok',
                              hintText: 'Contoh: 10',
                              suffixText: 'unit',
                              prefixIcon: Icon(Icons.layers_outlined),
                            ),
                            validator: _validateStock,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            border: Border(
              top: BorderSide(color: AppTheme.border),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                height: 50,
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('product_form_submit_button'),
                  onPressed: isSubmitting ? null : _handleSubmit,
                  child: isSubmitting
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AppTheme.textMuted,
                              ),
                            ),
                            SizedBox(width: 12),
                            Text('Menyimpan...'),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(Icons.save_outlined, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              widget.isEditMode
                                  ? 'Simpan Perubahan'
                                  : 'Simpan Barang',
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Formatter untuk memastikan input SKU otomatis menjadi huruf kapital.
class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}
