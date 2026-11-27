import 'package:flutter/foundation.dart';

import '../models/stock_mutation.dart';
import '../services/product_service.dart';

/// State management khusus untuk riwayat mutasi stok (*Inventory Ledger*).
///
/// Mengelola pengambilan data riwayat, filter tipe (`ALL`, `IN`, `OUT`),
/// status loading/error, serta pembersihan memori saat logout.
class MutationProvider extends ChangeNotifier {
  MutationProvider({this._productService});

  static const String filterAll = 'ALL';
  static const String filterIn = StockMutation.typeIn;
  static const String filterOut = StockMutation.typeOut;

  ProductService? _productService;
  ProductService get _service => _productService ??= ProductService();

  List<StockMutation> _mutations = <StockMutation>[];
  String _selectedFilter = filterAll;
  bool _isLoading = false;
  String? _errorMessage;
  int _activeRequestId = 0;
  bool _isDisposed = false;

  /// Daftar riwayat mutasi stok sesuai filter yang sedang aktif.
  List<StockMutation> get mutations =>
      List<StockMutation>.unmodifiable(_mutations);

  /// Filter tipe mutasi aktif (`ALL`, `IN`, atau `OUT`).
  String get selectedFilter => _selectedFilter;

  /// Menandakan proses pengambilan riwayat mutasi sedang berlangsung.
  bool get isLoading => _isLoading;

  /// Pesan kesalahan terakhir dari proses pengambilan data, jika ada.
  String? get errorMessage => _errorMessage;

  /// Mengambil riwayat mutasi stok terbaru dari Supabase sesuai [selectedFilter].
  Future<void> fetchMutations() async {
    final requestId = ++_activeRequestId;
    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    final typeFilter = _selectedFilter == filterAll ? null : _selectedFilter;

    try {
      final fetchedMutations =
          await _service.getStockMutations(typeFilter: typeFilter);
      if (requestId != _activeRequestId || _isDisposed) return;

      _mutations = List<StockMutation>.from(fetchedMutations);
      _errorMessage = null;
    } catch (error) {
      if (requestId != _activeRequestId || _isDisposed) return;
      _errorMessage = _extractErrorMessage(error);
    } finally {
      if (requestId == _activeRequestId && !_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Mengubah filter tipe mutasi (`ALL`, `IN`, `OUT`) lalu memuat ulang data.
  Future<void> setFilter(String filter) async {
    final normalized = _normalizeFilter(filter);
    if (_selectedFilter == normalized && _errorMessage == null) return;

    _selectedFilter = normalized;
    _mutations = <StockMutation>[];
    await fetchMutations();
  }

  /// Membersihkan seluruh riwayat mutasi dan mereset state di memori saat logout.
  void clearMutations() {
    _activeRequestId++;
    _mutations = <StockMutation>[];
    _selectedFilter = filterAll;
    _isLoading = false;
    _errorMessage = null;
    _safeNotifyListeners();
  }

  String _normalizeFilter(String filter) {
    final upper = filter.trim().toUpperCase();
    if (upper == filterIn || upper == filterOut) {
      return upper;
    }
    return filterAll;
  }

  String _extractErrorMessage(Object error) {
    const prefix = 'Exception: ';
    final rawMessage = error.toString().trim();
    if (rawMessage.startsWith(prefix)) {
      return rawMessage.substring(prefix.length).trim();
    }
    return rawMessage.isNotEmpty
        ? rawMessage
        : 'Terjadi kesalahan tak terduga. Silakan coba lagi.';
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
