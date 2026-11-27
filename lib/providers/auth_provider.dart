import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_service.dart';

/// State management autentikasi dan sinkronisasi sesi Supabase Auth.
class AuthProvider extends ChangeNotifier {
  AuthProvider({this._authService}) {
    _initialize();
  }

  AuthService? _authService;
  AuthService get _service => _authService ??= AuthService();

  bool _isLoading = false;
  User? _user;
  bool _isDisposed = false;
  StreamSubscription<AuthState>? _authSubscription;

  /// Menandakan proses autentikasi (masuk, daftar, atau keluar) sedang berjalan.
  bool get isLoading => _isLoading;

  /// Data pengguna yang sedang aktif, atau `null` jika belum login.
  User? get user => _user;

  /// Bernilai `true` apabila pengguna sedang terautentikasi.
  bool get isAuthenticated => _user != null;

  /// Alamat email pengguna yang sedang login, jika tersedia.
  String? get userEmail => _user?.email;

  void _initialize() {
    _user = _service.currentUser;
    _authSubscription = _service.authStateChanges.listen(
      _handleAuthStateChange,
      onError: (_) {
        // Abaikan error stream sementara agar aplikasi tetap stabil.
      },
    );
  }

  void _handleAuthStateChange(AuthState authState) {
    final nextUser = authState.event == AuthChangeEvent.signedOut
        ? null
        : (authState.session?.user ?? _service.currentUser);

    if (_user?.id == nextUser?.id && _user?.email == nextUser?.email) {
      return;
    }

    _user = nextUser;
    _safeNotifyListeners();
  }

  /// Masuk menggunakan [email] dan [password].
  ///
  /// Mengembalikan `null` jika berhasil, atau pesan error [String] jika gagal.
  Future<String?> signIn(String email, String password) async {
    if (_isLoading) {
      return 'Proses autentikasi masih berjalan. Mohon tunggu sebentar.';
    }

    _isLoading = true;
    _safeNotifyListeners();

    try {
      final response = await _service.signIn(email, password);
      _user = response.session?.user ?? response.user ?? _service.currentUser;
      return null;
    } catch (error) {
      return _extractErrorMessage(error);
    } finally {
      _isLoading = false;
      _safeNotifyListeners();
    }
  }

  /// Mendaftarkan akun staf baru menggunakan [email] dan [password].
  ///
  /// Mengembalikan `null` jika berhasil, atau pesan error [String] jika gagal.
  Future<String?> signUp(String email, String password) async {
    if (_isLoading) {
      return 'Proses autentikasi masih berjalan. Mohon tunggu sebentar.';
    }

    _isLoading = true;
    _safeNotifyListeners();

    try {
      final response = await _service.signUp(email, password);
      if (response.session != null) {
        _user = response.session!.user;
      }
      return null;
    } catch (error) {
      return _extractErrorMessage(error);
    } finally {
      _isLoading = false;
      _safeNotifyListeners();
    }
  }

  /// Keluar dari sesi login saat ini.
  ///
  /// Mengembalikan `null` jika berhasil, atau pesan error [String] jika gagal.
  Future<String?> signOut() async {
    if (_isLoading) {
      return 'Proses autentikasi masih berjalan. Mohon tunggu sebentar.';
    }

    _isLoading = true;
    _safeNotifyListeners();

    try {
      await _service.signOut();
      _user = null;
      return null;
    } catch (error) {
      return _extractErrorMessage(error);
    } finally {
      _isLoading = false;
      _safeNotifyListeners();
    }
  }

  String _extractErrorMessage(Object error) {
    const prefix = 'Exception: ';
    final rawMessage = error.toString().trim();
    if (rawMessage.startsWith(prefix)) {
      return rawMessage.substring(prefix.length).trim();
    }
    return rawMessage.isNotEmpty
        ? rawMessage
        : 'Terjadi kesalahan autentikasi. Silakan coba lagi.';
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _authSubscription?.cancel();
    super.dispose();
  }
}
