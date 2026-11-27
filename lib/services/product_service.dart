import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/product_model.dart';

/// Service untuk operasi CRUD tabel `products` di Supabase PostgreSQL.
class ProductService {
  ProductService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  static const String _tableName = 'products';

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

  /// Memperbarui jumlah stok barang secara langsung berdasarkan [id].
  Future<Product> updateStock(int id, int newStock) async {
    if (newStock < 0) {
      throw Exception('Stok barang tidak boleh minus di bawah 0.');
    }

    try {
      final Map<String, dynamic> response = await _client
          .from(_tableName)
          .update(<String, dynamic>{'stock': newStock})
          .eq('id', id)
          .select()
          .single();

      return Product.fromJson(response);
    } on PostgrestException catch (e) {
      throw _mapPostgrestException(e, fallbackAction: 'memperbarui stok barang');
    } catch (_) {
      throw Exception(
        'Gagal memperbarui stok barang. Periksa koneksi internet Anda dan coba lagi.',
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
