import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/product_model.dart';
import '../providers/auth_provider.dart';
import '../providers/mutation_provider.dart';
import '../providers/product_provider.dart';
import '../widgets/product_card.dart';
import 'mutation_history_screen.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';

/// Halaman utama daftar inventaris gudang.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final NumberFormat _countFormatter = NumberFormat.decimalPattern('id_ID');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<AuthProvider>().isAuthenticated) {
        context.read<ProductProvider>().fetchProducts();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    final provider = context.read<ProductProvider>();
    await provider.fetchProducts();

    if (!mounted) return;
    final error = provider.errorMessage;
    if (error != null && provider.products.isNotEmpty) {
      _showSnackBar(error, isError: true);
    }
  }

  Future<void> _handleAdjustStock(Product product, int delta) async {
    final productId = product.id;
    if (productId == null) {
      _showSnackBar('ID barang tidak valid.', isError: true);
      return;
    }

    final errorMessage =
        await context.read<ProductProvider>().adjustStock(productId, delta);

    if (!mounted || errorMessage == null) return;
    _showSnackBar(errorMessage, isError: true);
  }

  void _clearSearch() {
    _searchController.clear();
    context.read<ProductProvider>().setSearchQuery('');
  }

  Future<void> _openAddProductForm() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const ProductFormScreen(),
      ),
    );
  }

  Future<void> _openProductDetail(Product product) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProductDetailScreen(product: product),
      ),
    );
  }

  Future<void> _openMutationHistory() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const MutationHistoryScreen(),
      ),
    );
  }

  Future<void> _confirmAndLogout() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.isLoading) return;

    final productProvider = context.read<ProductProvider>();
    final mutationProvider = context.read<MutationProvider>();
    final userEmail = authProvider.userEmail?.trim();
    final displayEmail =
        (userEmail != null && userEmail.isNotEmpty) ? userEmail : 'Akun Staf';

    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final textTheme = Theme.of(dialogContext).textTheme;
        return AlertDialog(
          title: const Text('Keluar dari Akun?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Anda sedang masuk sebagai:',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 18,
                      color: AppTheme.primarySlate,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        displayEmail,
                        style: textTheme.labelLarge,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Sesi Anda akan diakhiri dan Anda harus masuk kembali untuk mengakses inventaris.',
                style: textTheme.bodyMedium,
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('confirm_logout_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.error,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Keluar'),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true || !mounted) return;

    productProvider.clearProducts();
    mutationProvider.clearMutations();
    final errorMessage = await authProvider.signOut();

    if (!mounted) return;
    if (errorMessage != null) {
      _showSnackBar(errorMessage, isError: true);
      if (authProvider.isAuthenticated) {
        productProvider.fetchProducts();
      }
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.error : AppTheme.primarySlate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final isAuthLoading =
        context.select<AuthProvider, bool>((auth) => auth.isLoading);
    final hasSearchQuery = provider.searchQuery.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mini Inventory ERP'),
        actions: <Widget>[
          IconButton(
            key: const Key('home_history_button'),
            tooltip: 'Riwayat Mutasi',
            onPressed: _openMutationHistory,
            icon: const Icon(Icons.history),
          ),
          IconButton(
            key: const Key('home_logout_button'),
            tooltip: 'Keluar',
            onPressed: isAuthLoading ? null : _confirmAndLogout,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          // Bagian atas tetap: Summary Banner & Kolom Pencarian.
          Container(
            color: AppTheme.surface,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _SummaryCard(
                        label: 'Total SKU',
                        value: _countFormatter.format(provider.totalSku),
                        icon: Icons.qr_code_2_rounded,
                        accentColor: AppTheme.primarySlate,
                        badgeBackground: AppTheme.surfaceSubtle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _SummaryCard(
                        label: 'Total Unit Stok',
                        value: _countFormatter.format(provider.totalStock),
                        icon: Icons.inventory_2_outlined,
                        accentColor: AppTheme.primaryBlue,
                        badgeBackground: const Color(0xFFDBEAFE),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: provider.setSearchQuery,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Cari nama barang atau SKU...',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppTheme.textMuted,
                    ),
                    suffixIcon: hasSearchQuery
                        ? IconButton(
                            tooltip: 'Hapus pencarian',
                            onPressed: _clearSearch,
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppTheme.textSecondary,
                            ),
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
          const Divider(),

          // Konten utama: Loading, Error, Empty, atau Daftar Produk.
          Expanded(
            child: _buildBodyContent(provider),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddProductForm,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Barang'),
      ),
    );
  }

  Widget _buildBodyContent(ProductProvider provider) {
    // State 1: Loading awal
    if (provider.isLoading && provider.products.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Memuat data inventaris...'),
            ],
          ),
        ),
      );
    }

    // State 2: Error (ketika belum ada data yang berhasil dimuat)
    if (provider.errorMessage != null && provider.products.isEmpty) {
      return RefreshIndicator(
        onRefresh: _handleRefresh,
        child: _ScrollableStateWrapper(
          child: _FeedbackStateView(
            icon: Icons.cloud_off_rounded,
            iconColor: AppTheme.error,
            iconBackground: const Color(0xFFFEE2E2),
            title: 'Gagal Memuat Inventaris',
            message: provider.errorMessage!,
            actionLabel: 'Coba Lagi',
            onAction: provider.fetchProducts,
          ),
        ),
      );
    }

    final filteredProducts = provider.filteredProducts;

    // State 3: Empty (gudang kosong vs hasil pencarian tidak ditemukan)
    if (filteredProducts.isEmpty) {
      final isSearchEmpty =
          provider.products.isNotEmpty && provider.searchQuery.trim().isNotEmpty;

      return RefreshIndicator(
        onRefresh: _handleRefresh,
        child: _ScrollableStateWrapper(
          child: isSearchEmpty
              ? _FeedbackStateView(
                  icon: Icons.search_off_rounded,
                  iconColor: AppTheme.primaryBlue,
                  iconBackground: const Color(0xFFDBEAFE),
                  title: 'Barang Tidak Ditemukan',
                  message:
                      'Tidak ada barang yang cocok dengan "${provider.searchQuery.trim()}".',
                  actionLabel: 'Reset Pencarian',
                  onAction: _clearSearch,
                )
              : const _FeedbackStateView(
                  icon: Icons.inventory_2_outlined,
                  iconColor: AppTheme.primarySlate,
                  iconBackground: AppTheme.surfaceSubtle,
                  title: 'Gudang Masih Kosong',
                  message:
                      'Belum ada barang terdaftar. Tekan tombol "+ Tambah Barang" untuk mulai mencatat inventaris.',
                ),
        ),
      );
    }

    // State 4: Success
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        itemCount: filteredProducts.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final product = filteredProducts[index];
          return ProductCard(
            key: ValueKey<Object>(product.id ?? product.sku),
            product: product,
            isUpdating: provider.isUpdatingStock(product.id),
            onIncrement: () => _handleAdjustStock(product, 1),
            onDecrement: () => _handleAdjustStock(product, -1),
            onTap: () => _openProductDetail(product),
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
    required this.badgeBackground,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;
  final Color badgeBackground;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: badgeBackground,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleLarge?.copyWith(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScrollableStateWrapper extends StatelessWidget {
  const _ScrollableStateWrapper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(child: child),
          ),
        );
      },
    );
  }
}

class _FeedbackStateView extends StatelessWidget {
  const _FeedbackStateView({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 88),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: iconBackground,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 32, color: iconColor),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
