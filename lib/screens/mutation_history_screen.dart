import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/stock_mutation.dart';
import '../providers/mutation_provider.dart';

/// Halaman riwayat mutasi stok (*Inventory Ledger*) untuk audit transaksi gudang.
class MutationHistoryScreen extends StatefulWidget {
  const MutationHistoryScreen({super.key});

  @override
  State<MutationHistoryScreen> createState() => _MutationHistoryScreenState();
}

class _MutationHistoryScreenState extends State<MutationHistoryScreen> {
  static final DateFormat _timestampFormatter = DateFormat('dd MMM yyyy, HH:mm');
  static final NumberFormat _countFormatter =
      NumberFormat.decimalPattern('id_ID');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<MutationProvider>().fetchMutations();
    });
  }

  Future<void> _handleRefresh() async {
    final provider = context.read<MutationProvider>();
    await provider.fetchMutations();

    if (!mounted) return;
    final error = provider.errorMessage;
    if (error != null && provider.mutations.isNotEmpty) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MutationProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Mutasi Stok'),
      ),
      body: Column(
        children: <Widget>[
          // Bar filter tipe mutasi: Semua, Masuk (IN), Keluar (OUT).
          Container(
            width: double.infinity,
            color: AppTheme.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  _MutationFilterChip(
                    key: const Key('mutation_filter_all'),
                    label: 'Semua',
                    isSelected:
                        provider.selectedFilter == MutationProvider.filterAll,
                    selectedColor: AppTheme.primarySlate,
                    selectedBackground: const Color(0xFFE2E8F0),
                    onSelected: () =>
                        provider.setFilter(MutationProvider.filterAll),
                  ),
                  const SizedBox(width: 8),
                  _MutationFilterChip(
                    key: const Key('mutation_filter_in'),
                    label: 'Masuk (IN)',
                    isSelected:
                        provider.selectedFilter == MutationProvider.filterIn,
                    selectedColor: AppTheme.success,
                    selectedBackground: const Color(0xFFDCFCE7),
                    onSelected: () =>
                        provider.setFilter(MutationProvider.filterIn),
                  ),
                  const SizedBox(width: 8),
                  _MutationFilterChip(
                    key: const Key('mutation_filter_out'),
                    label: 'Keluar (OUT)',
                    isSelected:
                        provider.selectedFilter == MutationProvider.filterOut,
                    selectedColor: AppTheme.error,
                    selectedBackground: const Color(0xFFFEE2E2),
                    onSelected: () =>
                        provider.setFilter(MutationProvider.filterOut),
                  ),
                ],
              ),
            ),
          ),
          const Divider(),

          // Konten utama: Loading, Error, Empty, atau Daftar Kartu Mutasi.
          Expanded(
            child: _buildBodyContent(provider),
          ),
        ],
      ),
    );
  }

  Widget _buildBodyContent(MutationProvider provider) {
    // State 1: Loading
    if (provider.isLoading && provider.mutations.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Memuat riwayat mutasi...'),
            ],
          ),
        ),
      );
    }

    // State 2: Error
    if (provider.errorMessage != null && provider.mutations.isEmpty) {
      return RefreshIndicator(
        onRefresh: _handleRefresh,
        child: _ScrollableStateWrapper(
          child: _FeedbackStateView(
            icon: Icons.cloud_off_rounded,
            iconColor: AppTheme.error,
            iconBackground: const Color(0xFFFEE2E2),
            title: 'Gagal Memuat Riwayat',
            message: provider.errorMessage!,
            actionLabel: 'Coba Lagi',
            onAction: provider.fetchMutations,
          ),
        ),
      );
    }

    // State 3: Empty
    if (provider.mutations.isEmpty) {
      final (String title, String message) = switch (provider.selectedFilter) {
        MutationProvider.filterIn => (
            'Belum Ada Mutasi Masuk',
            'Riwayat transaksi barang masuk (IN) akan muncul di sini setelah stok ditambahkan.',
          ),
        MutationProvider.filterOut => (
            'Belum Ada Mutasi Keluar',
            'Riwayat transaksi barang keluar (OUT) akan muncul di sini setelah stok dikurangi.',
          ),
        _ => (
            'Belum Ada Riwayat Mutasi',
            'Setiap penyesuaian stok (+) atau (-) akan otomatis tercatat di sini sebagai jejak audit gudang.',
          ),
      };

      return RefreshIndicator(
        onRefresh: _handleRefresh,
        child: _ScrollableStateWrapper(
          child: _FeedbackStateView(
            icon: Icons.history_rounded,
            iconColor: AppTheme.primarySlate,
            iconBackground: AppTheme.surfaceSubtle,
            title: title,
            message: message,
          ),
        ),
      );
    }

    // State 4: Success
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: provider.mutations.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final mutation = provider.mutations[index];
          return _MutationCard(
            key: ValueKey<int>(mutation.id),
            mutation: mutation,
            timestampText:
                _timestampFormatter.format(mutation.createdAt.toLocal()),
            countFormatter: _countFormatter,
          );
        },
      ),
    );
  }
}

class _MutationFilterChip extends StatelessWidget {
  const _MutationFilterChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.selectedColor,
    required this.selectedBackground,
    required this.onSelected,
  });

  final String label;
  final bool isSelected;
  final Color selectedColor;
  final Color selectedBackground;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      onSelected: (_) => onSelected(),
      backgroundColor: AppTheme.surface,
      selectedColor: selectedBackground,
      side: BorderSide(
        color: isSelected ? selectedColor : AppTheme.border,
        width: isSelected ? 1.2 : 1,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      labelStyle: TextStyle(
        color: isSelected ? selectedColor : AppTheme.textSecondary,
        fontSize: 13,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    );
  }
}

class _MutationCard extends StatelessWidget {
  const _MutationCard({
    super.key,
    required this.mutation,
    required this.timestampText,
    required this.countFormatter,
  });

  final StockMutation mutation;
  final String timestampText;
  final NumberFormat countFormatter;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isIn = mutation.isIn;
    final accentColor = isIn ? AppTheme.success : AppTheme.error;
    final badgeBackground =
        isIn ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
    final absDelta = mutation.quantityChange.abs();
    final formattedDelta =
        '${isIn ? '+' : '-'}${countFormatter.format(absDelta)}';
    final displayNote =
        mutation.note.isNotEmpty ? mutation.note : 'Tanpa catatan';
    final displayEmail =
        mutation.userEmail.isNotEmpty ? mutation.userEmail : 'Staf tidak diketahui';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Baris atas: Badge IN (+X) / OUT (-X) dan waktu transaksi.
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        isIn
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded,
                        size: 14,
                        color: accentColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${mutation.type} $formattedDelta',
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                const Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: AppTheme.textMuted,
                ),
                const SizedBox(width: 4),
                Text(
                  timestampText,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Nama barang & kode SKU.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    mutation.productName.isNotEmpty
                        ? mutation.productName
                        : 'Produk Tanpa Nama',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      color: AppTheme.textPrimary,
                      height: 1.25,
                    ),
                  ),
                ),
                if (mutation.productSku.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceSubtle,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Text(
                      mutation.productSku,
                      style: const TextStyle(
                        color: AppTheme.primarySlate,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),

            // Perubahan stok (stockBefore → stockAfter).
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 16,
                    color: AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Perubahan Stok',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${countFormatter.format(mutation.stockBefore)} → ${countFormatter.format(mutation.stockAfter)}',
                    style: textTheme.labelLarge?.copyWith(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 10),

            // Catatan & email staf pelaku transaksi.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.notes_rounded,
                    size: 15,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    displayNote,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.person_outline_rounded,
                  size: 15,
                  color: AppTheme.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    displayEmail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      color: AppTheme.primarySlate,
                      fontWeight: FontWeight.w600,
                    ),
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
      padding: const EdgeInsets.all(32),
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
