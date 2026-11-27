import 'package:flutter/foundation.dart';

/// Model data riwayat mutasi stok yang memetakan tabel `stock_mutations` di Supabase.
@immutable
class StockMutation {
  const StockMutation({
    required this.id,
    this.productId,
    required this.productSku,
    required this.productName,
    required this.type,
    required this.quantityChange,
    required this.stockBefore,
    required this.stockAfter,
    required this.note,
    required this.userEmail,
    required this.createdAt,
  });

  static const String typeIn = 'IN';
  static const String typeOut = 'OUT';

  final int id;
  final int? productId;
  final String productSku;
  final String productName;
  final String type;
  final int quantityChange;
  final int stockBefore;
  final int stockAfter;
  final String note;
  final String userEmail;
  final DateTime createdAt;

  /// Menandakan mutasi merupakan transaksi barang masuk (`IN`).
  bool get isIn => type == typeIn;

  /// Menandakan mutasi merupakan transaksi barang keluar (`OUT`).
  bool get isOut => type == typeOut;

  /// Membuat instance [StockMutation] dari JSON/Map hasil query Supabase.
  factory StockMutation.fromJson(Map<String, dynamic> json) {
    final rawType = (json['type'] ?? '').toString().trim().toUpperCase();
    final parsedChange = _parseInt(json['quantity_change']);
    final resolvedType = rawType == typeIn || rawType == typeOut
        ? rawType
        : (parsedChange < 0 ? typeOut : typeIn);

    return StockMutation(
      id: _parseInt(json['id']),
      productId: _parseNullableInt(json['product_id']),
      productSku: (json['product_sku'] ?? '').toString().trim(),
      productName: (json['product_name'] ?? '').toString().trim(),
      type: resolvedType,
      quantityChange: parsedChange,
      stockBefore: _parseInt(json['stock_before']),
      stockAfter: _parseInt(json['stock_after']),
      note: (json['note'] ?? '').toString().trim(),
      userEmail: (json['user_email'] ?? '').toString().trim(),
      createdAt: _parseDateTime(json['created_at']),
    );
  }

  /// Mengonversi [StockMutation] menjadi Map JSON sesuai nama kolom PostgreSQL.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'product_id': productId,
      'product_sku': productSku,
      'product_name': productName,
      'type': type,
      'quantity_change': quantityChange,
      'stock_before': stockBefore,
      'stock_after': stockAfter,
      'note': note,
      'user_email': userEmail,
      'created_at': createdAt.toIso8601String(),
    };
  }

  static int? _parseNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString().trim());
  }

  static int _parseInt(dynamic value) {
    return _parseNullableInt(value) ?? 0;
  }

  static DateTime _parseDateTime(dynamic value) {
    if (value is DateTime) return value;
    if (value != null) {
      final parsed = DateTime.tryParse(value.toString());
      if (parsed != null) return parsed;
    }
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StockMutation &&
        other.id == id &&
        other.productId == productId &&
        other.productSku == productSku &&
        other.productName == productName &&
        other.type == type &&
        other.quantityChange == quantityChange &&
        other.stockBefore == stockBefore &&
        other.stockAfter == stockAfter &&
        other.note == note &&
        other.userEmail == userEmail &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        productId,
        productSku,
        productName,
        type,
        quantityChange,
        stockBefore,
        stockAfter,
        note,
        userEmail,
        createdAt,
      );

  @override
  String toString() {
    return 'StockMutation(id: $id, productId: $productId, '
        'productSku: $productSku, productName: $productName, type: $type, '
        'quantityChange: $quantityChange, stockBefore: $stockBefore, '
        'stockAfter: $stockAfter, note: $note, userEmail: $userEmail, '
        'createdAt: $createdAt)';
  }
}
