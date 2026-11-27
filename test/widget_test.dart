import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mini_inventory_app/core/utils/currency_formatter.dart';
import 'package:mini_inventory_app/main.dart';
import 'package:mini_inventory_app/models/product_model.dart';
import 'package:mini_inventory_app/providers/product_provider.dart';
import 'package:mini_inventory_app/screens/product_detail_screen.dart';
import 'package:mini_inventory_app/screens/product_form_screen.dart';
import 'package:mini_inventory_app/services/product_service.dart';

class _FakeProductService implements ProductService {
  _FakeProductService({
    List<Product>? initialProducts,
    this.fetchError,
    this.updateStockError,
    this.getProductsHandler,
    this.updateStockHandler,
    this.addProductHandler,
  })  : _products = List<Product>.from(initialProducts ?? const <Product>[]),
        _nextId = _computeNextId(initialProducts);

  static int _computeNextId(List<Product>? products) {
    if (products == null || products.isEmpty) return 1;
    var maxId = 0;
    for (final product in products) {
      final id = product.id ?? 0;
      if (id > maxId) maxId = id;
    }
    return maxId + 1;
  }

  final List<Product> _products;
  int _nextId;

  Object? fetchError;
  Object? updateStockError;
  Object? deleteProductError;

  Future<List<Product>> Function()? getProductsHandler;
  Future<Product> Function(int id, int newStock)? updateStockHandler;
  Future<Product> Function(Product product)? addProductHandler;

  int getProductsCallCount = 0;
  int updateStockCallCount = 0;
  int addProductCallCount = 0;
  int updateProductCallCount = 0;
  int deleteProductCallCount = 0;

  @override
  Future<List<Product>> getProducts() async {
    getProductsCallCount++;
    if (getProductsHandler != null) {
      return getProductsHandler!();
    }
    if (fetchError != null) {
      throw fetchError!;
    }
    return List<Product>.from(_products);
  }

  @override
  Future<Product> updateStock(int id, int newStock) async {
    updateStockCallCount++;
    if (updateStockHandler != null) {
      return updateStockHandler!(id, newStock);
    }
    if (updateStockError != null) {
      throw updateStockError!;
    }
    final index = _products.indexWhere((product) => product.id == id);
    if (index == -1) {
      throw Exception('Barang tidak ditemukan.');
    }
    final updated = _products[index].copyWith(stock: newStock);
    _products[index] = updated;
    return updated;
  }

  @override
  Future<Product> addProduct(Product product) async {
    addProductCallCount++;
    if (addProductHandler != null) {
      return addProductHandler!(product);
    }
    final duplicateExists = _products.any(
      (item) => item.sku.toUpperCase() == product.sku.trim().toUpperCase(),
    );
    if (duplicateExists) {
      throw Exception(
        'Kode SKU sudah terdaftar. Gunakan kode SKU lain yang unik.',
      );
    }

    final created = product.copyWith(
      id: _nextId++,
      sku: product.sku.trim(),
      name: product.name.trim(),
      category: product.category.trim(),
      createdAt: product.createdAt ?? DateTime.utc(2026, 11, 28, 1),
    );
    _products.insert(0, created);
    return created;
  }

  @override
  Future<Product> updateProduct(Product product) async {
    updateProductCallCount++;
    final productId = product.id;
    if (productId == null) {
      throw Exception('ID barang tidak ditemukan untuk proses pembaruan.');
    }
    final duplicateExists = _products.any(
      (item) =>
          item.id != productId &&
          item.sku.toUpperCase() == product.sku.trim().toUpperCase(),
    );
    if (duplicateExists) {
      throw Exception(
        'Kode SKU sudah terdaftar. Gunakan kode SKU lain yang unik.',
      );
    }
    final index = _products.indexWhere((item) => item.id == productId);
    if (index == -1) {
      throw Exception('Data barang tidak ditemukan atau sudah dihapus.');
    }

    final updated = _products[index].copyWith(
      sku: product.sku.trim(),
      name: product.name.trim(),
      category: product.category.trim(),
      price: product.price,
      stock: product.stock,
    );
    _products[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteProduct(int id) async {
    deleteProductCallCount++;
    if (deleteProductError != null) {
      throw deleteProductError!;
    }
    _products.removeWhere((item) => item.id == id);
  }
}

List<Product> _sampleProducts() {
  return <Product>[
    Product(
      id: 1,
      sku: 'SKU-KB-001',
      name: 'Keyboard Mechanical',
      category: 'Aksesoris',
      price: 650000,
      stock: 12,
      createdAt: DateTime.utc(2026, 11, 27, 10),
    ),
    Product(
      id: 2,
      sku: 'SKU-MS-002',
      name: 'Mouse Wireless',
      category: 'Aksesoris',
      price: 250000,
      stock: 3,
      createdAt: DateTime.utc(2026, 11, 27, 9),
    ),
    Product(
      id: 3,
      sku: 'SKU-MN-003',
      name: 'Monitor 24 Inch',
      category: 'Display',
      price: 2100000,
      stock: 0,
      createdAt: DateTime.utc(2026, 11, 27, 8),
    ),
  ];
}

void main() {
  group('formatRupiah', () {
    test('formats whole rupiah amounts with Indonesian separators', () {
      expect(formatRupiah(650000), 'Rp 650.000');
      expect(formatRupiah(0), 'Rp 0');
      expect(formatRupiah(12500000), 'Rp 12.500.000');
    });
  });

  group('Product model', () {
    test('fromJson safely converts int/num price to double', () {
      final product = Product.fromJson(<String, dynamic>{
        'id': 1,
        'sku': 'SKU-KB-001',
        'name': 'Keyboard Mechanical',
        'category': 'Aksesoris',
        'price': 650000,
        'stock': 12,
        'created_at': '2026-11-27T10:00:00.000Z',
      });

      expect(product.id, 1);
      expect(product.sku, 'SKU-KB-001');
      expect(product.name, 'Keyboard Mechanical');
      expect(product.category, 'Aksesoris');
      expect(product.price, 650000.0);
      expect(product.stock, 12);
      expect(product.createdAt, DateTime.utc(2026, 11, 27, 10));
    });

    test('copyWith and toJson preserve and update fields accurately', () {
      const original = Product(
        id: 2,
        sku: 'SKU-MS-002',
        name: 'Mouse Wireless',
        category: 'Aksesoris',
        price: 250000,
        stock: 5,
      );

      final updated = original.copyWith(stock: 8, price: 275000);
      expect(updated.id, 2);
      expect(updated.sku, 'SKU-MS-002');
      expect(updated.stock, 8);
      expect(updated.price, 275000.0);

      final json = updated.toJson();
      expect(json['id'], 2);
      expect(json['sku'], 'SKU-MS-002');
      expect(json['stock'], 8);
      expect(json['price'], 275000.0);
    });
  });

  group('ProductProvider', () {
    test('fetchProducts computes totalSku, totalStock, and filters cleanly',
        () async {
      final service = _FakeProductService(initialProducts: _sampleProducts());
      final provider = ProductProvider(productService: service);

      await provider.fetchProducts();

      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.totalSku, 3);
      expect(provider.totalStock, 15);
      expect(provider.filteredProducts, hasLength(3));

      provider.setSearchQuery('keyboard');
      expect(provider.filteredProducts.map((p) => p.id), <int?>[1]);

      provider.setSearchQuery('SKU-MN-003');
      expect(provider.filteredProducts.map((p) => p.id), <int?>[3]);

      provider.setSearchQuery('tidak-ada');
      expect(provider.filteredProducts, isEmpty);
    });

    test('fetchProducts exposes clean errorMessage on failure', () async {
      final service = _FakeProductService(
        fetchError: Exception('Koneksi internet terputus.'),
      );
      final provider = ProductProvider(productService: service);

      await provider.fetchProducts();

      expect(provider.isLoading, isFalse);
      expect(provider.products, isEmpty);
      expect(provider.errorMessage, 'Koneksi internet terputus.');
    });

    test('adjustStock updates optimistically and prevents spam race condition',
        () async {
      final completer = Completer<Product>();
      final sample = _sampleProducts();
      final service = _FakeProductService(
        initialProducts: sample,
        updateStockHandler: (id, newStock) => completer.future,
      );
      final provider = ProductProvider(productService: service);
      await provider.fetchProducts();

      final firstCall = provider.adjustStock(1, 1);

      expect(provider.products.first.stock, 13);
      expect(provider.isUpdatingStock(1), isTrue);

      final ignoredResult = await provider.adjustStock(1, 1);
      expect(ignoredResult, isNull);
      expect(service.updateStockCallCount, 1);

      completer.complete(sample.first.copyWith(stock: 13));
      final firstResult = await firstCall;

      expect(firstResult, isNull);
      expect(provider.isUpdatingStock(1), isFalse);
      expect(provider.products.first.stock, 13);
    });

    test('adjustStock prevents negative stock without hitting service',
        () async {
      final service = _FakeProductService(initialProducts: _sampleProducts());
      final provider = ProductProvider(productService: service);
      await provider.fetchProducts();

      final error = await provider.adjustStock(3, -1);

      expect(error, isNotNull);
      expect(service.updateStockCallCount, 0);
      expect(provider.products.firstWhere((p) => p.id == 3).stock, 0);
    });

    test('adjustStock rolls back local stock and returns error on failure',
        () async {
      final service = _FakeProductService(
        initialProducts: _sampleProducts(),
        updateStockError: Exception('Koneksi ke Supabase terputus.'),
      );
      final provider = ProductProvider(productService: service);
      await provider.fetchProducts();

      final error = await provider.adjustStock(2, 1);

      expect(error, 'Koneksi ke Supabase terputus.');
      expect(provider.isUpdatingStock(2), isFalse);
      expect(provider.products.firstWhere((p) => p.id == 2).stock, 3);
    });

    test('addProduct syncs local list and prevents double-submit', () async {
      final completer = Completer<Product>();
      final service = _FakeProductService(
        initialProducts: _sampleProducts(),
        addProductHandler: (_) => completer.future,
      );
      final provider = ProductProvider(productService: service);
      await provider.fetchProducts();

      const newProduct = Product(
        sku: 'SKU-HD-004',
        name: 'Headset Gaming',
        category: 'Audio',
        price: 450000,
        stock: 7,
      );

      final firstCall = provider.addProduct(newProduct);
      expect(provider.isSubmitting, isTrue);

      // Panggilan kedua saat masih submitting harus ditolak tanpa memanggil service.
      final duplicateCallError = await provider.addProduct(newProduct);
      expect(duplicateCallError, isNotNull);
      expect(service.addProductCallCount, 1);

      completer.complete(
        newProduct.copyWith(
          id: 4,
          createdAt: DateTime.utc(2026, 11, 28, 1),
        ),
      );
      final firstResult = await firstCall;

      expect(firstResult, isNull);
      expect(provider.isSubmitting, isFalse);
      expect(provider.totalSku, 4);
      expect(provider.totalStock, 22);
      expect(provider.products.first.sku, 'SKU-HD-004');
    });

    test('addProduct returns clear error on duplicate SKU', () async {
      final service = _FakeProductService(initialProducts: _sampleProducts());
      final provider = ProductProvider(productService: service);
      await provider.fetchProducts();

      final error = await provider.addProduct(
        const Product(
          sku: 'SKU-KB-001',
          name: 'Keyboard Duplikat',
          category: 'Aksesoris',
          price: 500000,
          stock: 4,
        ),
      );

      expect(
        error,
        'Kode SKU sudah terdaftar. Gunakan kode SKU lain yang unik.',
      );
      expect(provider.isSubmitting, isFalse);
      expect(provider.totalSku, 3);
    });

    test('updateProduct updates matching item in local state', () async {
      final service = _FakeProductService(initialProducts: _sampleProducts());
      final provider = ProductProvider(productService: service);
      await provider.fetchProducts();

      final target = provider.getProductById(2)!;
      final error = await provider.updateProduct(
        target.copyWith(
          name: 'Mouse Wireless Pro',
          price: 325000,
          stock: 10,
        ),
      );

      expect(error, isNull);
      expect(provider.isSubmitting, isFalse);
      final updated = provider.getProductById(2)!;
      expect(updated.name, 'Mouse Wireless Pro');
      expect(updated.price, 325000);
      expect(updated.stock, 10);
      expect(provider.totalStock, 22);
    });

    test('deleteProduct removes item from local state and handles failure',
        () async {
      final service = _FakeProductService(initialProducts: _sampleProducts());
      final provider = ProductProvider(productService: service);
      await provider.fetchProducts();

      final deleteError = await provider.deleteProduct(2);
      expect(deleteError, isNull);
      expect(provider.isSubmitting, isFalse);
      expect(provider.getProductById(2), isNull);
      expect(provider.totalSku, 2);

      service.deleteProductError = Exception('Gagal menghapus barang.');
      final failureMessage = await provider.deleteProduct(1);
      expect(failureMessage, 'Gagal menghapus barang.');
      expect(provider.getProductById(1), isNotNull);
    });
  });

  group('HomeScreen widget tests', () {
    testWidgets(
      'displays summary banner, product cards, search with clear, and bottom list padding',
      (WidgetTester tester) async {
        final service = _FakeProductService(initialProducts: _sampleProducts());

        await tester.pumpWidget(MiniInventoryApp(productService: service));
        await tester.pumpAndSettle();

        expect(find.text('Mini Inventory ERP'), findsOneWidget);
        expect(find.text('Total SKU'), findsOneWidget);
        expect(find.text('Total Unit Stok'), findsOneWidget);
        expect(find.text('15'), findsOneWidget);

        expect(find.text('Keyboard Mechanical'), findsOneWidget);
        expect(find.text('SKU-KB-001'), findsOneWidget);
        expect(find.text('Rp 650.000'), findsOneWidget);
        expect(find.text('Stok Menipis'), findsOneWidget);

        // Pastikan ListView memiliki padding bawah >= 88 agar tidak tertutup FAB.
        final listView = tester.widget<ListView>(find.byType(ListView));
        final padding = listView.padding! as EdgeInsets;
        expect(padding.bottom, greaterThanOrEqualTo(88));

        // Scroll ke kartu ketiga untuk memverifikasi badge stok habis.
        await tester.scrollUntilVisible(
          find.text('Stok Habis'),
          200,
          scrollable: find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        );
        expect(find.text('Stok Habis'), findsOneWidget);

        // Cari berdasarkan SKU dan uji state hasil pencarian kosong.
        await tester.enterText(find.byType(TextField), 'tidak-ada');
        await tester.pumpAndSettle();
        expect(find.text('Barang Tidak Ditemukan'), findsOneWidget);

        // Klik tombol clear (X) di search bar.
        await tester.tap(find.byTooltip('Hapus pencarian'));
        await tester.pumpAndSettle();
        expect(find.text('Keyboard Mechanical'), findsOneWidget);
      },
    );

    testWidgets('shows loading, error with retry, and empty warehouse states',
        (WidgetTester tester) async {
      final fetchCompleter = Completer<List<Product>>();
      final service = _FakeProductService(
        getProductsHandler: () => fetchCompleter.future,
      );

      await tester.pumpWidget(MiniInventoryApp(productService: service));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      fetchCompleter.completeError(Exception('Server tidak merespons.'));
      await tester.pumpAndSettle();

      expect(find.text('Gagal Memuat Inventaris'), findsOneWidget);
      expect(find.text('Server tidak merespons.'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      service.getProductsHandler = () async => <Product>[];
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Gudang Masih Kosong'), findsOneWidget);
    });

    testWidgets(
      'quick stock buttons update UI and show SnackBar on rollback failure',
      (WidgetTester tester) async {
        final service = _FakeProductService(
          initialProducts: <Product>[
            const Product(
              id: 1,
              sku: 'SKU-KB-001',
              name: 'Keyboard Mechanical',
              category: 'Aksesoris',
              price: 650000,
              stock: 1,
            ),
          ],
        );

        await tester.pumpWidget(MiniInventoryApp(productService: service));
        await tester.pumpAndSettle();

        expect(find.text('1 unit'), findsOneWidget);

        await tester.tap(find.byTooltip('Kurangi stok'));
        await tester.pumpAndSettle();
        expect(find.text('0 unit'), findsOneWidget);
        expect(service.updateStockCallCount, 1);

        await tester.tap(find.byTooltip('Kurangi stok'));
        await tester.pumpAndSettle();
        expect(service.updateStockCallCount, 1);

        service.updateStockError = Exception('Gagal menyimpan stok.');
        await tester.tap(find.byTooltip('Tambah stok'));
        await tester.pumpAndSettle();

        expect(find.text('0 unit'), findsOneWidget);
        expect(find.text('Gagal menyimpan stok.'), findsOneWidget);
      },
    );
  });

  group('Full CRUD flow widget tests', () {
    testWidgets(
      'validates form inputs, handles duplicate SKU error without closing, and adds product with loading state',
      (WidgetTester tester) async {
        final service = _FakeProductService(initialProducts: _sampleProducts());

        await tester.pumpWidget(MiniInventoryApp(productService: service));
        await tester.pumpAndSettle();

        // Buka halaman tambah barang lewat FAB.
        await tester.tap(find.text('Tambah Barang'));
        await tester.pumpAndSettle();
        expect(find.byType(ProductFormScreen), findsOneWidget);

        final submitFinder = find.byKey(const Key('product_form_submit_button'));

        // Submit kosong -> validasi seluruh field wajib muncul.
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(find.text('SKU wajib diisi.'), findsOneWidget);
        expect(find.text('Nama barang wajib diisi.'), findsOneWidget);
        expect(find.text('Kategori wajib diisi.'), findsOneWidget);
        expect(find.text('Harga wajib diisi.'), findsOneWidget);
        expect(find.text('Stok wajib diisi.'), findsOneWidget);

        // Validasi angka negatif dan bukan bilangan bulat.
        await tester.enterText(
          find.byKey(const Key('product_form_sku_field')),
          'sku-kb-001',
        );
        await tester.enterText(
          find.byKey(const Key('product_form_name_field')),
          'Headset Studio',
        );
        await tester.enterText(
          find.byKey(const Key('product_form_category_field')),
          'Audio',
        );
        await tester.enterText(
          find.byKey(const Key('product_form_price_field')),
          '-5000',
        );
        await tester.enterText(
          find.byKey(const Key('product_form_stock_field')),
          '2.5',
        );
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(find.text('Harga tidak boleh negatif.'), findsOneWidget);
        expect(find.text('Stok harus berupa bilangan bulat.'), findsOneWidget);

        // Pastikan SKU otomatis menjadi huruf kapital.
        final skuField = tester.widget<TextFormField>(
          find.byKey(const Key('product_form_sku_field')),
        );
        expect(skuField.controller?.text, 'SKU-KB-001');

        // Perbaiki harga & stok, namun SKU masih duplikat -> error SnackBar, form tetap terbuka.
        await tester.enterText(
          find.byKey(const Key('product_form_price_field')),
          '450000',
        );
        await tester.enterText(
          find.byKey(const Key('product_form_stock_field')),
          '8',
        );
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Kode SKU sudah terdaftar. Gunakan kode SKU lain yang unik.',
          ),
          findsOneWidget,
        );
        expect(find.byType(ProductFormScreen), findsOneWidget);
        expect(find.text('Headset Studio'), findsOneWidget);

        // Ganti SKU menjadi unik dan uji loading state + pencegahan double-submit.
        final addCompleter = Completer<Product>();
        service.addProductHandler = (product) => addCompleter.future;

        await tester.enterText(
          find.byKey(const Key('product_form_sku_field')),
          'sku-hd-004',
        );
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pump();

        expect(find.text('Menyimpan...'), findsOneWidget);
        final disabledButton = tester.widget<ElevatedButton>(submitFinder);
        expect(disabledButton.onPressed, isNull);

        addCompleter.complete(
          Product(
            id: 4,
            sku: 'SKU-HD-004',
            name: 'Headset Studio',
            category: 'Audio',
            price: 450000,
            stock: 8,
            createdAt: DateTime.utc(2026, 11, 28, 1),
          ),
        );
        await tester.pumpAndSettle();

        // Form tertutup, kembali ke HomeScreen, barang baru muncul & SnackBar tampil.
        expect(find.byType(ProductFormScreen), findsNothing);
        expect(find.text('Headset Studio'), findsOneWidget);
        expect(find.text('SKU-HD-004'), findsOneWidget);
        expect(
          find.text('Barang "Headset Studio" berhasil ditambahkan.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'navigates to ProductDetailScreen, edits product, and deletes after AlertDialog confirmation',
      (WidgetTester tester) async {
        final sample = _sampleProducts();
        final service = _FakeProductService(initialProducts: sample);

        await tester.pumpWidget(MiniInventoryApp(productService: service));
        await tester.pumpAndSettle();

        // Ketuk kartu Mouse Wireless (stok 3 -> low stock) untuk membuka halaman detail.
        await tester.tap(find.text('Mouse Wireless'));
        await tester.pumpAndSettle();

        expect(find.byType(ProductDetailScreen), findsOneWidget);
        expect(find.text('Detail Barang'), findsOneWidget);
        expect(find.text('Mouse Wireless'), findsOneWidget);
        expect(find.text('SKU-MS-002'), findsWidgets);
        expect(find.text('Rp 250.000'), findsOneWidget);
        expect(find.text('Stok Menipis'), findsOneWidget);

        final expectedDate = DateFormat('dd MMM yyyy, HH:mm')
            .format(sample[1].createdAt!.toLocal());
        expect(find.text(expectedDate), findsOneWidget);

        // Uji Edit dari halaman Detail.
        final editButton = find.byKey(const Key('product_detail_edit_button'));
        await tester.ensureVisible(editButton);
        await tester.tap(editButton);
        await tester.pumpAndSettle();

        expect(find.byType(ProductFormScreen), findsOneWidget);
        expect(find.text('Edit Barang'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('product_form_name_field')),
          'Mouse Wireless Ergonomic',
        );
        await tester.enterText(
          find.byKey(const Key('product_form_stock_field')),
          '9',
        );

        final submitFinder = find.byKey(const Key('product_form_submit_button'));
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        // Kembali ke Detail dengan data terbaru.
        expect(find.byType(ProductDetailScreen), findsOneWidget);
        expect(find.text('Mouse Wireless Ergonomic'), findsOneWidget);
        expect(find.text('Stok Aman'), findsOneWidget);
        expect(find.text('9 unit'), findsOneWidget);

        // Tekan tombol Hapus -> muncul AlertDialog konfirmasi.
        final deleteButton =
            find.byKey(const Key('product_detail_delete_button'));
        await tester.ensureVisible(deleteButton);
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();

        expect(find.text('Hapus Mouse Wireless Ergonomic?'), findsOneWidget);

        // Tekan Batal -> batal menghapus.
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(service.deleteProductCallCount, 0);
        expect(find.byType(ProductDetailScreen), findsOneWidget);

        // Tekan Hapus lagi lalu konfirmasi di AlertDialog.
        await tester.ensureVisible(deleteButton);
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm_delete_product_button')));
        await tester.pumpAndSettle();

        // Kembali ke HomeScreen, barang hilang dari daftar, SnackBar konfirmasi tampil.
        expect(service.deleteProductCallCount, 1);
        expect(find.byType(ProductDetailScreen), findsNothing);
        expect(find.text('Mouse Wireless Ergonomic'), findsNothing);
        expect(
          find.text('Barang "Mouse Wireless Ergonomic" berhasil dihapus.'),
          findsOneWidget,
        );
      },
    );
  });
}
