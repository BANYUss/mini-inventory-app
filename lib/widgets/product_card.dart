import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/currency_formatter.dart';
import '../models/product_model.dart';

/// Kartu ringkas untuk menampilkan informasi barang dan kontrol stok cepat (+/-).
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    this.isUpdating = false,
    this.onIncrement,
    this.onDecrement,
    this.onTap,
  });

  /// Batas stok rendah untuk menandai barang yang perlu segera di-restock.
  static const int lowStockThreshold = 5;

  final Product product;
  final bool isUpdating;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final VoidCallback? onTap;

  bool get _isOutOfStock => product.stock <= 0;
  bool get _isLowStock => product.stock <= lowStockThreshold;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stockColor = _isOutOfStock
        ? AppTheme.error
        : (_isLowStock ? AppTheme.warning : AppTheme.textPrimary);

    final canDecrement = !isUpdating && !_isOutOfStock && onDecrement != null;
    final canIncrement = !isUpdating && onIncrement != null;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Baris atas: Badge SKU, Kategori, dan indikator low stock.
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  _SkuBadge(sku: product.sku),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      product.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  if (_isLowStock) ...<Widget>[
                    const SizedBox(width: 8),
                    _StockStatusBadge(isOutOfStock: _isOutOfStock),
                  ],
                ],
              ),
              const SizedBox(height: 10),

              // Nama barang.
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(
                  color: AppTheme.textPrimary,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 6),

              // Harga satuan dalam format Rupiah.
              Text(
                formatRupiah(product.price),
                style: textTheme.bodyLarge?.copyWith(
                  color: AppTheme.primaryBlue,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 12),

              // Baris bawah: Indikator stok & tombol cepat (-) (+).
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Stok Tersedia',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _isOutOfStock
                                    ? AppTheme.error
                                    : (_isLowStock
                                        ? AppTheme.warning
                                        : AppTheme.success),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${product.stock} unit',
                              style: textTheme.titleMedium?.copyWith(
                                color: stockColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _StockActionButton(
                        icon: Icons.remove_rounded,
                        tooltip: 'Kurangi stok',
                        onPressed: canDecrement ? onDecrement : null,
                        backgroundColor: AppTheme.surfaceSubtle,
                        foregroundColor: AppTheme.primarySlate,
                        borderColor: AppTheme.border,
                      ),
                      SizedBox(
                        width: 40,
                        child: Center(
                          child: isUpdating
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  '${product.stock}',
                                  style: textTheme.titleMedium?.copyWith(
                                    color: stockColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                      _StockActionButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Tambah stok',
                        onPressed: canIncrement ? onIncrement : null,
                        backgroundColor: AppTheme.primaryBlue,
                        foregroundColor: Colors.white,
                        borderColor: AppTheme.primaryBlue,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkuBadge extends StatelessWidget {
  const _SkuBadge({required this.sku});

  final String sku;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.border),
      ),
      child: Text(
        sku,
        style: const TextStyle(
          color: AppTheme.primarySlate,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _StockStatusBadge extends StatelessWidget {
  const _StockStatusBadge({required this.isOutOfStock});

  final bool isOutOfStock;

  @override
  Widget build(BuildContext context) {
    final backgroundColor =
        isOutOfStock ? const Color(0xFFFEE2E2) : const Color(0xFFFEF3C7);
    final foregroundColor = isOutOfStock ? AppTheme.error : AppTheme.warning;
    final label = isOutOfStock ? 'Stok Habis' : 'Stok Menipis';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foregroundColor,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StockActionButton extends StatelessWidget {
  const _StockActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderColor,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null;

    final button = Material(
      color: isEnabled ? backgroundColor : AppTheme.surfaceSubtle,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isEnabled ? borderColor : AppTheme.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            icon,
            size: 20,
            color: isEnabled ? foregroundColor : AppTheme.textMuted,
          ),
        ),
      ),
    );

    return Tooltip(
      message: tooltip,
      child: isEnabled
          ? button
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: button,
            ),
    );
  }
}
