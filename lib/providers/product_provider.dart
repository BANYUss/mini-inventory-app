import 'package:flutter/foundation.dart';

import '../models/product_model.dart';
import '../services/product_service.dart';

/// State management utama untuk daftar barang inventaris.
///
/// Mengelola pengambilan data, pencarian real-time, ringkasan inventaris,
/// serta pembaruan stok cepat (*optimistic UI*) dengan proteksi *race condition*.
class ProductProvider extends ChangeNotifier {
  ProductProvider({this._productService});

  ProductService? _productService;
  ProductService get _service => _productService ??= ProductService();

  List<Product> _products = <Product>[];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String _searchQuery = '';
  final Set<int> _updatingStockIds = <int>{};
  bool _isDisposed = false;

  /// Seluruh daftar produk yang tersimpan di state lokal.
  List<Product> get products => List<Product>.unmodifiable(_products);

  /// Menandakan proses pengambilan daftar produk sedang berlangsung.
  bool get isLoading => _isLoading;

  /// Menandakan proses simpan (tambah/edit) atau hapus produk sedang berlangsung.
  bool get isSubmitting => _isSubmitting;

  /// Pesan kesalahan terakhir dari proses pengambilan data, jika ada.
  String? get errorMessage => _errorMessage;

  /// Kata kunci pencarian yang sedang aktif.
  String get searchQuery => _searchQuery;

  /// Kumpulan ID produk yang sedang memproses pembaruan stok.
  Set<int> get updatingStockIds => Set<int>.unmodifiable(_updatingStockIds);

  /// Mengecek apakah produk dengan [productId] sedang memperbarui stok.
  bool isUpdatingStock(int? productId) =>
      productId != null && _updatingStockIds.contains(productId);

  /// Mencari produk berdasarkan [id] dari state lokal.
  Product? getProductById(int? id) {
    if (id == null) return null;
    for (final product in _products) {
      if (product.id == id) {
        return product;
      }
    }
    return null;
  }

  /// Daftar produk yang telah disaring secara *case-insensitive*
  /// berdasarkan [Product.name] atau [Product.sku].
  List<Product> get filteredProducts {
    final normalizedQuery = _searchQuery.trim().toLowerCase();
    if (normalizedQuery.isEmpty) {
      return List<Product>.unmodifiable(_products);
    }

    return List<Product>.unmodifiable(
      _products.where((product) {
        final nameMatches =
            product.name.toLowerCase().contains(normalizedQuery);
        final skuMatches = product.sku.toLowerCase().contains(normalizedQuery);
        return nameMatches || skuMatches;
      }),
    );
  }

  /// Jumlah total jenis barang (SKU) yang terdaftar di gudang.
  int get totalSku => _products.length;

  /// Jumlah total seluruh unit stok dari semua barang di gudang.
  int get totalStock =>
      _products.fold<int>(0, (sum, product) => sum + product.stock);

  /// Mengambil daftar produk terbaru dari Supabase melalui [ProductService].
  Future<void> fetchProducts() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final fetchedProducts = await _service.getProducts();
      _products = List<Product>.from(fetchedProducts);
      _errorMessage = null;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
    } finally {
      _isLoading = false;
      _safeNotifyListeners();
    }
  }

  /// Memperbarui kata kunci pencarian secara langsung.
  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _safeNotifyListeners();
  }

  /// Menyesuaikan stok barang sebesar [delta] secara atomik melalui RPC
  /// menggunakan pendekatan *optimistic UI* dengan *rollback* otomatis.
  ///
  /// Mengembalikan `null` jika berhasil (atau diabaikan karena sedang diproses),
  /// atau mengembalikan pesan error [String] jika validasi/request gagal
  /// sehingga UI dapat menampilkannya melalui `SnackBar`.
  Future<String?> adjustStock(
    int productId,
    int delta, {
    String note = 'Penyesuaian cepat',
  }) async {
    if (delta == 0) return null;

    // Cegah spam / race condition saat request stok produk ini masih berjalan.
    if (_updatingStockIds.contains(productId)) {
      return null;
    }

    final index = _products.indexWhere((product) => product.id == productId);
    if (index == -1) {
      return 'Data barang tidak ditemukan.';
    }

    final previousProduct = _products[index];
    final nextStock = previousProduct.stock + delta;

    if (nextStock < 0) {
      return 'Stok barang tidak boleh kurang dari 0.';
    }

    // Optimistic update: ubah state lokal secara instan agar terasa responsif.
    _updatingStockIds.add(productId);
    _products[index] = previousProduct.copyWith(stock: nextStock);
    _safeNotifyListeners();

    try {
      final updatedStock = await _service.adjustStockAtomic(
        productId,
        delta,
        note: note,
      );
      final currentIndex =
          _products.indexWhere((product) => product.id == productId);
      if (currentIndex != -1) {
        _products[currentIndex] =
            _products[currentIndex].copyWith(stock: updatedStock);
      }
      return null;
    } catch (error) {
      // Rollback ke stok sebelumnya apabila pembaruan ke server gagal.
      final currentIndex =
          _products.indexWhere((product) => product.id == productId);
      if (currentIndex != -1) {
        _products[currentIndex] = previousProduct;
      }
      return _extractErrorMessage(error);
    } finally {
      _updatingStockIds.remove(productId);
      _safeNotifyListeners();
    }
  }

  /// Menambahkan barang baru ke Supabase dan langsung menyinkronkan state lokal.
  ///
  /// Mengembalikan `null` jika berhasil, atau pesan error [String] jika gagal.
  Future<String?> addProduct(Product product) async {
    if (_isSubmitting) {
      return 'Proses sebelumnya masih berjalan. Mohon tunggu sebentar.';
    }

    _isSubmitting = true;
    _safeNotifyListeners();

    try {
      final createdProduct = await _service.addProduct(product);
      _products.insert(0, createdProduct);
      _errorMessage = null;
      return null;
    } catch (error) {
      return _extractErrorMessage(error);
    } finally {
      _isSubmitting = false;
      _safeNotifyListeners();
    }
  }

  /// Memperbarui data barang di Supabase dan menyinkronkan state lokal.
  ///
  /// Mengembalikan `null` jika berhasil, atau pesan error [String] jika gagal.
  Future<String?> updateProduct(Product product) async {
    if (_isSubmitting) {
      return 'Proses sebelumnya masih berjalan. Mohon tunggu sebentar.';
    }

    if (product.id == null) {
      return 'ID barang tidak valid untuk proses pembaruan.';
    }

    _isSubmitting = true;
    _safeNotifyListeners();

    try {
      final updatedProduct = await _service.updateProduct(product);
      final targetId = updatedProduct.id ?? product.id;
      final index = _products.indexWhere((item) => item.id == targetId);
      if (index != -1) {
        _products[index] = updatedProduct;
      } else {
        _products.insert(0, updatedProduct);
      }
      _errorMessage = null;
      return null;
    } catch (error) {
      return _extractErrorMessage(error);
    } finally {
      _isSubmitting = false;
      _safeNotifyListeners();
    }
  }

  /// Menghapus barang dari Supabase dan menghapusnya dari daftar lokal.
  ///
  /// Mengembalikan `null` jika berhasil, atau pesan error [String] jika gagal.
  Future<String?> deleteProduct(int id) async {
    if (_isSubmitting) {
      return 'Proses sebelumnya masih berjalan. Mohon tunggu sebentar.';
    }

    _isSubmitting = true;
    _safeNotifyListeners();

    try {
      await _service.deleteProduct(id);
      _products.removeWhere((item) => item.id == id);
      _updatingStockIds.remove(id);
      return null;
    } catch (error) {
      return _extractErrorMessage(error);
    } finally {
      _isSubmitting = false;
      _safeNotifyListeners();
    }
  }

  /// Membersihkan seluruh daftar produk dan state sementara di memori saat logout.
  void clearProducts() {
    _products = <Product>[];
    _isLoading = false;
    _isSubmitting = false;
    _errorMessage = null;
    _searchQuery = '';
    _updatingStockIds.clear();
    _safeNotifyListeners();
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
