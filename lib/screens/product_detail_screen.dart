import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/currency_formatter.dart';
import '../models/product_model.dart';
import '../providers/product_provider.dart';
import '../widgets/product_card.dart';
import 'product_form_screen.dart';

/// Halaman detail informasi lengkap barang beserta aksi Edit dan Hapus.
class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({
    super.key,
    required this.product,
  });

  final Product product;

  static final DateFormat _createdAtFormatter = DateFormat('dd MMM yyyy, HH:mm');
  static final NumberFormat _countFormatter = NumberFormat.decimalPattern('id_ID');

  String _formatCreatedAt(DateTime? createdAt) {
    if (createdAt == null) return '-';
    return _createdAtFormatter.format(createdAt.toLocal());
  }

  Future<void> _openEditForm(
    BuildContext context,
    Product currentProduct,
  ) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProductFormScreen(product: currentProduct),
      ),
    );
  }

  Future<void> _confirmAndDelete(
    BuildContext context,
    Product currentProduct,
  ) async {
    final provider = context.read<ProductProvider>();
    if (provider.isSubmitting) return;

    final productId = currentProduct.id;
    if (productId == null) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('ID barang tidak valid untuk dihapus.'),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Hapus ${currentProduct.name}?'),
          content: Text(
            'Barang "${currentProduct.name}" (${currentProduct.sku}) akan dihapus '
            'secara permanen dari inventaris. Tindakan ini tidak dapat dibatalkan.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('confirm_delete_product_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.error,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true || !context.mounted) return;

    final errorMessage = await provider.deleteProduct(productId);
    if (!context.mounted) return;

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

    messenger.showSnackBar(
      SnackBar(
        content: Text('Barang "${currentProduct.name}" berhasil dihapus.'),
        backgroundColor: AppTheme.primarySlate,
      ),
    );

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final currentProduct = provider.getProductById(product.id) ?? product;
    final isSubmitting = provider.isSubmitting;
    final textTheme = Theme.of(context).textTheme;

    final isOutOfStock = currentProduct.stock <= 0;
    final isLowStock = currentProduct.stock <= ProductCard.lowStockThreshold;
    final stockColor = isOutOfStock
        ? AppTheme.error
        : (isLowStock ? AppTheme.warning : AppTheme.success);
    final stockStatusLabel = isOutOfStock
        ? 'Stok Habis'
        : (isLowStock ? 'Stok Menipis' : 'Stok Aman');
    final stockStatusBg = isOutOfStock
        ? const Color(0xFFFEE2E2)
        : (isLowStock ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7));
    final stockHelperNote = isOutOfStock
        ? 'Stok kosong. Segera lakukan pengadaan ulang.'
        : (isLowStock
            ? 'Stok berada pada batas rendah (<= ${ProductCard.lowStockThreshold} unit).'
            : 'Ketersediaan stok dalam kondisi aman.');
    final inventoryValue = currentProduct.price * currentProduct.stock;

    return PopScope(
      canPop: !isSubmitting,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detail Barang'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Kartu Ringkasan Utama Produk
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            _DetailBadge(
                              label: currentProduct.sku,
                              backgroundColor: AppTheme.surfaceSubtle,
                              foregroundColor: AppTheme.primarySlate,
                              borderColor: AppTheme.border,
                            ),
                            const Spacer(),
                            _DetailBadge(
                              label: stockStatusLabel,
                              backgroundColor: stockStatusBg,
                              foregroundColor: stockColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          currentProduct.name,
                          style: textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.category_outlined,
                              size: 16,
                              color: AppTheme.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                currentProduct.category,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppTheme.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Divider(),
                        const SizedBox(height: 16),
                        Text(
                          'Harga Satuan',
                          style: textTheme.labelMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatRupiah(currentProduct.price),
                          style: textTheme.headlineSmall?.copyWith(
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Kartu Status Stok
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Status Stok',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: stockStatusBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                isLowStock
                                    ? Icons.warning_amber_rounded
                                    : Icons.check_circle_outline_rounded,
                                color: stockColor,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${_countFormatter.format(currentProduct.stock)} unit',
                                    style: textTheme.titleLarge?.copyWith(
                                      color: stockColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    stockHelperNote,
                                    style: textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Kartu Informasi Terstruktur
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Informasi Produk',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        _DetailInfoRow(
                          icon: Icons.qr_code_2_rounded,
                          label: 'Kode SKU',
                          value: currentProduct.sku,
                        ),
                        const Divider(height: 24),
                        _DetailInfoRow(
                          icon: Icons.category_outlined,
                          label: 'Kategori',
                          value: currentProduct.category,
                        ),
                        const Divider(height: 24),
                        _DetailInfoRow(
                          icon: Icons.account_balance_wallet_outlined,
                          label: 'Nilai Total Stok',
                          value: formatRupiah(inventoryValue),
                        ),
                        const Divider(height: 24),
                        _DetailInfoRow(
                          icon: Icons.schedule_rounded,
                          label: 'Tanggal Dibuat',
                          value: _formatCreatedAt(currentProduct.createdAt),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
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
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: ElevatedButton.icon(
                      key: const Key('product_detail_edit_button'),
                      onPressed: isSubmitting
                          ? null
                          : () => _openEditForm(context, currentProduct),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      key: const Key('product_detail_delete_button'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.error,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () => _confirmAndDelete(context, currentProduct),
                      icon: isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.textMuted,
                              ),
                            )
                          : const Icon(Icons.delete_outline_rounded, size: 18),
                      label: Text(isSubmitting ? 'Menghapus...' : 'Hapus'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailBadge extends StatelessWidget {
  const _DetailBadge({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foregroundColor,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: AppTheme.textMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: textTheme.bodyMedium,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: textTheme.labelLarge?.copyWith(
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
