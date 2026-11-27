import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/product_model.dart';
import '../models/stock_mutation.dart';

/// Service untuk operasi CRUD tabel `products` dan ledger `stock_mutations`
/// di Supabase PostgreSQL.
class ProductService {
  ProductService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  static const String _tableName = 'products';
  static const String _mutationsTableName = 'stock_mutations';
  static const String _adjustStockRpcName = 'adjust_product_stock';
  static const int _mutationsLimit = 100;

  final SupabaseClient _client;

  /// Mengambil seluruh daftar barang dari database, diurutkan dari yang terbaru.
  Future<List<Product>> getProducts() async {
    try {
      final List<dynamic> response = await _client
          .from(_tableName)
          .select()
          .order('created_at', ascending: false);

      return response
          .map((item) => Product.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    } on PostgrestException catch (e) {
      throw _mapPostgrestException(e, fallbackAction: 'memuat daftar barang');
    } catch (_) {
      throw Exception(
        'Gagal memuat daftar barang. Periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }

  /// Menambahkan barang baru ke tabel `products`.
  Future<Product> addProduct(Product product) async {
    if (product.price < 0) {
      throw Exception('Harga barang tidak boleh kurang dari 0.');
    }
    if (product.stock < 0) {
      throw Exception('Stok barang tidak boleh kurang dari 0.');
    }

    try {
      final Map<String, dynamic> response = await _client
          .from(_tableName)
          .insert(product.toWritePayload())
          .select()
          .single();

      return Product.fromJson(response);
    } on PostgrestException catch (e) {
      throw _mapPostgrestException(e, fallbackAction: 'menambahkan barang');
    } catch (_) {
      throw Exception(
        'Gagal menambahkan barang. Periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }

  /// Memperbarui data barang yang sudah ada berdasarkan [Product.id].
  Future<Product> updateProduct(Product product) async {
    final productId = product.id;
    if (productId == null) {
      throw Exception('ID barang tidak ditemukan untuk proses pembaruan.');
    }
    if (product.price < 0) {
      throw Exception('Harga barang tidak boleh kurang dari 0.');
    }
    if (product.stock < 0) {
      throw Exception('Stok barang tidak boleh kurang dari 0.');
    }

    try {
      final Map<String, dynamic> response = await _client
          .from(_tableName)
          .update(product.toWritePayload())
          .eq('id', productId)
          .select()
          .single();

      return Product.fromJson(response);
    } on PostgrestException catch (e) {
      throw _mapPostgrestException(e, fallbackAction: 'memperbarui data barang');
    } catch (_) {
      throw Exception(
        'Gagal memperbarui data barang. Periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }

  /// Menyesuaikan stok barang secara atomik melalui RPC `adjust_product_stock`
  /// sekaligus mencatat riwayat transaksi ke tabel `stock_mutations`.
  ///
  /// Mengembalikan nilai stok terbaru (`int`) setelah transaksi berhasil.
  Future<int> adjustStockAtomic(
    int productId,
    int delta, {
    String note = 'Penyesuaian cepat',
  }) async {
    if (delta == 0) {
      throw Exception('Perubahan stok tidak boleh bernilai 0.');
    }

    try {
      final dynamic response = await _client.rpc(
        _adjustStockRpcName,
        params: <String, dynamic>{
          'p_product_id': productId,
          'p_delta': delta,
          'p_note': note,
        },
      );

      final updatedStock = _parseRpcStockResult(response);
      if (updatedStock == null) {
        throw Exception(
          'Respons server tidak valid saat memperbarui stok barang.',
        );
      }
      return updatedStock;
    } on PostgrestException catch (e) {
      throw _mapPostgrestException(e, fallbackAction: 'memperbarui stok barang');
    } on Exception {
      rethrow;
    } catch (_) {
      throw Exception(
        'Gagal memperbarui stok barang. Periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }

  /// Mengambil daftar riwayat mutasi stok dari tabel `stock_mutations`,
  /// diurutkan dari yang terbaru (maksimal 100 entri).
  Future<List<StockMutation>> getStockMutations({String? typeFilter}) async {
    try {
      var query = _client.from(_mutationsTableName).select();

      final normalizedFilter = typeFilter?.trim().toUpperCase();
      if (normalizedFilter == StockMutation.typeIn ||
          normalizedFilter == StockMutation.typeOut) {
        query = query.eq('type', normalizedFilter!);
      }

      final List<dynamic> response = await query
          .order('created_at', ascending: false)
          .limit(_mutationsLimit);

      return response
          .map(
            (item) =>
                StockMutation.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw _mapPostgrestException(
        e,
        fallbackAction: 'memuat riwayat mutasi stok',
      );
    } catch (_) {
      throw Exception(
        'Gagal memuat riwayat mutasi stok. Periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }

  /// Menghapus barang dari database berdasarkan [id].
  Future<void> deleteProduct(int id) async {
    try {
      await _client.from(_tableName).delete().eq('id', id);
    } on PostgrestException catch (e) {
      throw _mapPostgrestException(e, fallbackAction: 'menghapus barang');
    } catch (_) {
      throw Exception(
        'Gagal menghapus barang. Periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }

  int? _parseRpcStockResult(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    if (value is List && value.isNotEmpty) {
      return _parseRpcStockResult(value.first);
    }
    if (value is Map) {
      for (final key in const <String>[
        'stock_after',
        'new_stock',
        'stock',
        _adjustStockRpcName,
      ]) {
        if (value.containsKey(key)) {
          final parsed = _parseRpcStockResult(value[key]);
          if (parsed != null) return parsed;
        }
      }
      for (final entry in value.values) {
        final parsed = _parseRpcStockResult(entry);
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  Exception _mapPostgrestException(
    PostgrestException error, {
    required String fallbackAction,
  }) {
    switch (error.code) {
      case '23505':
        return Exception(
          'Kode SKU sudah terdaftar. Gunakan kode SKU lain yang unik.',
        );
      case '23502':
        return Exception(
          'Data wajib belum lengkap. Pastikan semua kolom penting sudah diisi.',
        );
      case '23503':
        return Exception(
          'Operasi ditolak karena data barang masih terhubung dengan data lain.',
        );
      case '22P02':
        return Exception(
          'Format data tidak valid. Periksa kembali nilai angka atau teks yang dimasukkan.',
        );
      case 'PGRST116':
        return Exception(
          'Data barang tidak ditemukan atau sudah dihapus sebelumnya.',
        );
      case '42501':
        return Exception(
          'Anda tidak memiliki izin untuk $fallbackAction.',
        );
      case 'P0001':
        final detail = error.message.trim();
        return Exception(
          detail.isNotEmpty ? detail : 'Gagal $fallbackAction.',
        );
      default:
        final detail = error.message.trim();
        return Exception(
          detail.isNotEmpty
              ? 'Gagal $fallbackAction: $detail'
              : 'Terjadi kesalahan pada server saat $fallbackAction.',
        );
    }
  }
}
