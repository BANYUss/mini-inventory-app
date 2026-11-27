/// Model data barang inventaris yang memetakan tabel `products` di Supabase.
class Product {
  const Product({
    this.id,
    required this.sku,
    required this.name,
    required this.category,
    this.price = 0,
    this.stock = 0,
    this.createdAt,
  });

  final int? id;
  final String sku;
  final String name;
  final String category;
  final double price;
  final int stock;
  final DateTime? createdAt;

  /// Membuat instance [Product] dari JSON/Map hasil query Supabase.
  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: _parseNullableInt(json['id']),
      sku: (json['sku'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      price: _parseDouble(json['price']),
      stock: _parseInt(json['stock']),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  /// Mengonversi [Product] menjadi Map JSON sesuai nama kolom PostgreSQL.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (id != null) 'id': id,
      'sku': sku,
      'name': name,
      'category': category,
      'price': price,
      'stock': stock,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  /// Mengembalikan payload kolom yang dapat ditulis untuk operasi insert/update.
  Map<String, dynamic> toWritePayload() {
    return <String, dynamic>{
      'sku': sku.trim(),
      'name': name.trim(),
      'category': category.trim(),
      'price': price,
      'stock': stock,
    };
  }

  /// Membuat salinan [Product] dengan nilai field tertentu yang diperbarui.
  Product copyWith({
    int? id,
    String? sku,
    String? name,
    String? category,
    double? price,
    int? stock,
    DateTime? createdAt,
  }) {
    return Product(
      id: id ?? this.id,
      sku: sku ?? this.sku,
      name: name ?? this.name,
      category: category ?? this.category,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static int? _parseNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static int _parseInt(dynamic value) {
    return _parseNullableInt(value) ?? 0;
  }

  static double _parseDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Product &&
        other.id == id &&
        other.sku == sku &&
        other.name == name &&
        other.category == category &&
        other.price == price &&
        other.stock == stock &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        sku,
        name,
        category,
        price,
        stock,
        createdAt,
      );

  @override
  String toString() {
    return 'Product(id: $id, sku: $sku, name: $name, category: $category, '
        'price: $price, stock: $stock, createdAt: $createdAt)';
  }
}
