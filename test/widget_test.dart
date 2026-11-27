import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mini_inventory_app/core/utils/currency_formatter.dart';
import 'package:mini_inventory_app/main.dart';
import 'package:mini_inventory_app/models/product_model.dart';
import 'package:mini_inventory_app/providers/auth_provider.dart';
import 'package:mini_inventory_app/providers/product_provider.dart';
import 'package:mini_inventory_app/screens/home_screen.dart';
import 'package:mini_inventory_app/screens/login_screen.dart';
import 'package:mini_inventory_app/screens/product_detail_screen.dart';
import 'package:mini_inventory_app/screens/product_form_screen.dart';
import 'package:mini_inventory_app/services/auth_service.dart';
import 'package:mini_inventory_app/services/product_service.dart';

User _sampleUser({
  String id = 'staff-user-1',
  String email = 'staf.gudang@erp.id',
}) {
  return User(
    id: id,
    appMetadata: const <String, dynamic>{},
    userMetadata: const <String, dynamic>{},
    aud: 'authenticated',
    createdAt: '2026-11-28T00:00:00.000Z',
    email: email,
  );
}

Session _sampleSession(User user) {
  return Session(
    accessToken: 'fake-access-token',
    tokenType: 'bearer',
    user: user,
  );
}

class _FakeAuthService implements AuthService {
  _FakeAuthService({
    User? initialUser,
    this.signUpRequiresConfirmation = false,
    this.signInHandler,
  }) : _currentUser = initialUser;

  final StreamController<AuthState> _authStateController =
      StreamController<AuthState>.broadcast();

  User? _currentUser;
  Object? signInError;
  Object? signUpError;
  Object? signOutError;
  bool signUpRequiresConfirmation;
  Future<AuthResponse> Function(String email, String password)? signInHandler;

  int signInCallCount = 0;
  int signUpCallCount = 0;
  int signOutCallCount = 0;

  bool get hasListener => _authStateController.hasListener;

  @override
  User? get currentUser => _currentUser;

  @override
  Stream<AuthState> get authStateChanges => _authStateController.stream;

  void emitAuthState(AuthChangeEvent event, User? user) {
    _currentUser = user;
    _authStateController.add(
      AuthState(event, user != null ? _sampleSession(user) : null),
    );
  }

  @override
  Future<AuthResponse> signIn(String email, String password) async {
    signInCallCount++;
    if (signInHandler != null) {
      return signInHandler!(email, password);
    }
    if (signInError != null) {
      throw signInError!;
    }
    final user = _sampleUser(email: email.trim());
    final session = _sampleSession(user);
    _currentUser = user;
    _authStateController.add(AuthState(AuthChangeEvent.signedIn, session));
    return AuthResponse(user: user, session: session);
  }

  @override
  Future<AuthResponse> signUp(String email, String password) async {
    signUpCallCount++;
    if (signUpError != null) {
      throw signUpError!;
    }
    final user = _sampleUser(id: 'new-staff-1', email: email.trim());
    if (signUpRequiresConfirmation) {
      return AuthResponse(user: user, session: null);
    }
    final session = _sampleSession(user);
    _currentUser = user;
    _authStateController.add(AuthState(AuthChangeEvent.signedIn, session));
    return AuthResponse(user: user, session: session);
  }

  @override
  Future<void> signOut() async {
    signOutCallCount++;
    if (signOutError != null) {
      throw signOutError!;
    }
    _currentUser = null;
    _authStateController.add(const AuthState(AuthChangeEvent.signedOut, null));
  }

  Future<void> dispose() => _authStateController.close();
}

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

  group('AuthProvider', () {
    test('syncs user from authStateChanges and cancels subscription on dispose',
        () async {
      final authService = _FakeAuthService();
      final provider = AuthProvider(authService: authService);

      expect(provider.isAuthenticated, isFalse);
      expect(authService.hasListener, isTrue);

      final user = _sampleUser(email: 'admin@gudang.id');
      authService.emitAuthState(AuthChangeEvent.signedIn, user);
      await Future<void>.delayed(Duration.zero);

      expect(provider.isAuthenticated, isTrue);
      expect(provider.userEmail, 'admin@gudang.id');

      authService.emitAuthState(AuthChangeEvent.signedOut, null);
      await Future<void>.delayed(Duration.zero);

      expect(provider.isAuthenticated, isFalse);
      expect(provider.user, isNull);

      provider.dispose();
      expect(authService.hasListener, isFalse);
      await authService.dispose();
    });

    test('signIn handles loading state, prevents double-submit, and maps errors',
        () async {
      final completer = Completer<AuthResponse>();
      final authService = _FakeAuthService(
        signInHandler: (_, _) => completer.future,
      );
      final provider = AuthProvider(authService: authService);

      final firstCall = provider.signIn('staf@erp.id', 'rahasia123');
      expect(provider.isLoading, isTrue);

      final duplicateError = await provider.signIn('staf@erp.id', 'rahasia123');
      expect(duplicateError, isNotNull);
      expect(authService.signInCallCount, 1);

      final user = _sampleUser(email: 'staf@erp.id');
      completer.complete(
        AuthResponse(user: user, session: _sampleSession(user)),
      );
      final firstError = await firstCall;

      expect(firstError, isNull);
      expect(provider.isLoading, isFalse);
      expect(provider.isAuthenticated, isTrue);
      expect(provider.userEmail, 'staf@erp.id');

      final signOutError = await provider.signOut();
      expect(signOutError, isNull);
      expect(provider.isAuthenticated, isFalse);

      authService.signInHandler = null;
      authService.signInError = Exception(
        'Email atau password salah. Periksa kembali data login Anda.',
      );
      final invalidError = await provider.signIn('staf@erp.id', 'salah123');
      expect(
        invalidError,
        'Email atau password salah. Periksa kembali data login Anda.',
      );
      expect(provider.isAuthenticated, isFalse);

      provider.dispose();
      await authService.dispose();
    });

    test('signUp handles email confirmation pending without authenticating early',
        () async {
      final authService = _FakeAuthService(signUpRequiresConfirmation: true);
      final provider = AuthProvider(authService: authService);

      final error = await provider.signUp('baru@erp.id', 'rahasia123');

      expect(error, isNull);
      expect(provider.isLoading, isFalse);
      expect(provider.isAuthenticated, isFalse);

      provider.dispose();
      await authService.dispose();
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

    test('clearProducts wipes in-memory products, query, and error state',
        () async {
      final service = _FakeProductService(initialProducts: _sampleProducts());
      final provider = ProductProvider(productService: service);

      await provider.fetchProducts();
      provider.setSearchQuery('keyboard');
      expect(provider.products, hasLength(3));

      provider.clearProducts();

      expect(provider.products, isEmpty);
      expect(provider.totalSku, 0);
      expect(provider.totalStock, 0);
      expect(provider.searchQuery, isEmpty);
      expect(provider.errorMessage, isNull);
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

  group('AuthGate & LoginScreen widget tests', () {
    testWidgets(
      'shows LoginScreen when unauthenticated, validates inputs, signs in, and logs out cleanly',
      (WidgetTester tester) async {
        final authService = _FakeAuthService();
        final productService = _FakeProductService(
          initialProducts: _sampleProducts(),
        );

        await tester.pumpWidget(
          MiniInventoryApp(
            authService: authService,
            productService: productService,
          ),
        );
        await tester.pumpAndSettle();

        // Belum login -> AuthGate menampilkan LoginScreen dan belum fetch produk.
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        expect(find.text('Mini Inventory ERP'), findsOneWidget);
        expect(productService.getProductsCallCount, 0);

        // Uji validasi email & password.
        final submitFinder = find.byKey(const Key('auth_submit_button'));
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(find.text('Email wajib diisi.'), findsOneWidget);
        expect(find.text('Password wajib diisi.'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'bukan-email',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          '123',
        );
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(find.text('Format email tidak valid.'), findsOneWidget);
        expect(find.text('Password minimal 6 karakter.'), findsOneWidget);

        // Uji toggle visibility password.
        expect(find.byTooltip('Tampilkan password'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('auth_toggle_password_visibility')),
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip('Sembunyikan password'), findsOneWidget);

        // Uji gagal login -> tampil SnackBar error dan tetap di LoginScreen.
        authService.signInError = Exception(
          'Email atau password salah. Periksa kembali data login Anda.',
        );
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'staf.gudang@erp.id',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'salah123',
        );
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Email atau password salah. Periksa kembali data login Anda.',
          ),
          findsOneWidget,
        );
        expect(find.byType(LoginScreen), findsOneWidget);

        // Uji login sukses dengan loading indicator -> AuthGate masuk ke HomeScreen.
        authService.signInError = null;
        final loginCompleter = Completer<AuthResponse>();
        authService.signInHandler = (_, _) => loginCompleter.future;

        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'rahasia123',
        );
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pump();

        expect(find.text('Memproses...'), findsOneWidget);
        expect(
          tester.widget<ElevatedButton>(submitFinder).onPressed,
          isNull,
        );

        final loggedInUser = _sampleUser(email: 'staf.gudang@erp.id');
        loginCompleter.complete(
          AuthResponse(
            user: loggedInUser,
            session: _sampleSession(loggedInUser),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(LoginScreen), findsNothing);
        expect(productService.getProductsCallCount, 1);
        expect(find.text('Keyboard Mechanical'), findsOneWidget);

        // Uji tombol Logout -> AlertDialog menampilkan email user yang sedang login.
        await tester.tap(find.byKey(const Key('home_logout_button')));
        await tester.pumpAndSettle();

        expect(find.text('Keluar dari Akun?'), findsOneWidget);
        expect(find.text('staf.gudang@erp.id'), findsOneWidget);

        // Tekan Batal -> tetap di HomeScreen.
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(authService.signOutCallCount, 0);

        // Konfirmasi Keluar -> clearProducts() + signOut() -> kembali ke LoginScreen.
        await tester.tap(find.byKey(const Key('home_logout_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm_logout_button')));
        await tester.pumpAndSettle();

        expect(authService.signOutCallCount, 1);
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);

        final loginContext = tester.element(find.byType(LoginScreen));
        expect(loginContext.read<ProductProvider>().products, isEmpty);

        await authService.dispose();
      },
    );

    testWidgets(
      'supports toggle to Daftar Akun Staf mode and shows confirmation SnackBar when email verification is needed',
      (WidgetTester tester) async {
        final authService = _FakeAuthService(signUpRequiresConfirmation: true);
        final productService = _FakeProductService();

        await tester.pumpWidget(
          MiniInventoryApp(
            authService: authService,
            productService: productService,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('auth_mode_signup_button')));
        await tester.pumpAndSettle();
        expect(find.text('Buat Akun Staf'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'staf.baru@erp.id',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'password123',
        );
        final submitFinder = find.byKey(const Key('auth_submit_button'));
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(authService.signUpCallCount, 1);
        expect(
          find.text(
            'Pendaftaran berhasil! Silakan cek email Anda untuk verifikasi lalu masuk.',
          ),
          findsOneWidget,
        );
        // Kembali ke mode Masuk agar user siap login setelah verifikasi.
        expect(find.text('Masuk ke Aplikasi'), findsOneWidget);

        await authService.dispose();
      },
    );
  });

  group('HomeScreen widget tests', () {
    testWidgets(
      'displays summary banner, product cards, search with clear, and bottom list padding',
      (WidgetTester tester) async {
        final authService = _FakeAuthService(initialUser: _sampleUser());
        final service = _FakeProductService(initialProducts: _sampleProducts());

        await tester.pumpWidget(
          MiniInventoryApp(
            authService: authService,
            productService: service,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mini Inventory ERP'), findsOneWidget);
        expect(find.text('Total SKU'), findsOneWidget);
        expect(find.text('Total Unit Stok'), findsOneWidget);
        expect(find.text('15'), findsOneWidget);

        expect(find.text('Keyboard Mechanical'), findsOneWidget);
        expect(find.text('SKU-KB-001'), findsOneWidget);
        expect(find.text('Rp 650.000'), findsOneWidget);
        expect(find.text('Stok Menipis'), findsOneWidget);

        final listView = tester.widget<ListView>(find.byType(ListView));
        final padding = listView.padding! as EdgeInsets;
        expect(padding.bottom, greaterThanOrEqualTo(88));

        await tester.scrollUntilVisible(
          find.text('Stok Habis'),
          200,
          scrollable: find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        );
        expect(find.text('Stok Habis'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'tidak-ada');
        await tester.pumpAndSettle();
        expect(find.text('Barang Tidak Ditemukan'), findsOneWidget);

        await tester.tap(find.byTooltip('Hapus pencarian'));
        await tester.pumpAndSettle();
        expect(find.text('Keyboard Mechanical'), findsOneWidget);

        await authService.dispose();
      },
    );

    testWidgets('shows loading, error with retry, and empty warehouse states',
        (WidgetTester tester) async {
      final authService = _FakeAuthService(initialUser: _sampleUser());
      final fetchCompleter = Completer<List<Product>>();
      final service = _FakeProductService(
        getProductsHandler: () => fetchCompleter.future,
      );

      await tester.pumpWidget(
        MiniInventoryApp(
          authService: authService,
          productService: service,
        ),
      );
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

      await authService.dispose();
    });

    testWidgets(
      'quick stock buttons update UI and show SnackBar on rollback failure',
      (WidgetTester tester) async {
        final authService = _FakeAuthService(initialUser: _sampleUser());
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

        await tester.pumpWidget(
          MiniInventoryApp(
            authService: authService,
            productService: service,
          ),
        );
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

        await authService.dispose();
      },
    );
  });

  group('Full CRUD flow widget tests', () {
    testWidgets(
      'validates form inputs, handles duplicate SKU error without closing, and adds product with loading state',
      (WidgetTester tester) async {
        final authService = _FakeAuthService(initialUser: _sampleUser());
        final service = _FakeProductService(initialProducts: _sampleProducts());

        await tester.pumpWidget(
          MiniInventoryApp(
            authService: authService,
            productService: service,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Tambah Barang'));
        await tester.pumpAndSettle();
        expect(find.byType(ProductFormScreen), findsOneWidget);

        final submitFinder = find.byKey(const Key('product_form_submit_button'));

        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(find.text('SKU wajib diisi.'), findsOneWidget);
        expect(find.text('Nama barang wajib diisi.'), findsOneWidget);
        expect(find.text('Kategori wajib diisi.'), findsOneWidget);
        expect(find.text('Harga wajib diisi.'), findsOneWidget);
        expect(find.text('Stok wajib diisi.'), findsOneWidget);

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

        final skuField = tester.widget<TextFormField>(
          find.byKey(const Key('product_form_sku_field')),
        );
        expect(skuField.controller?.text, 'SKU-KB-001');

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

        expect(find.byType(ProductFormScreen), findsNothing);
        expect(find.text('Headset Studio'), findsOneWidget);
        expect(find.text('SKU-HD-004'), findsOneWidget);
        expect(
          find.text('Barang "Headset Studio" berhasil ditambahkan.'),
          findsOneWidget,
        );

        await authService.dispose();
      },
    );

    testWidgets(
      'navigates to ProductDetailScreen, edits product, and deletes after AlertDialog confirmation',
      (WidgetTester tester) async {
        final authService = _FakeAuthService(initialUser: _sampleUser());
        final sample = _sampleProducts();
        final service = _FakeProductService(initialProducts: sample);

        await tester.pumpWidget(
          MiniInventoryApp(
            authService: authService,
            productService: service,
          ),
        );
        await tester.pumpAndSettle();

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

        expect(find.byType(ProductDetailScreen), findsOneWidget);
        expect(find.text('Mouse Wireless Ergonomic'), findsOneWidget);
        expect(find.text('Stok Aman'), findsOneWidget);
        expect(find.text('9 unit'), findsOneWidget);

        final deleteButton =
            find.byKey(const Key('product_detail_delete_button'));
        await tester.ensureVisible(deleteButton);
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();

        expect(find.text('Hapus Mouse Wireless Ergonomic?'), findsOneWidget);

        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(service.deleteProductCallCount, 0);
        expect(find.byType(ProductDetailScreen), findsOneWidget);

        await tester.ensureVisible(deleteButton);
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm_delete_product_button')));
        await tester.pumpAndSettle();

        expect(service.deleteProductCallCount, 1);
        expect(find.byType(ProductDetailScreen), findsNothing);
        expect(find.text('Mouse Wireless Ergonomic'), findsNothing);
        expect(
          find.text('Barang "Mouse Wireless Ergonomic" berhasil dihapus.'),
          findsOneWidget,
        );

        await authService.dispose();
      },
    );
  });
}
