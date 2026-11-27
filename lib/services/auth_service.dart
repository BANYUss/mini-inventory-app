import 'package:supabase_flutter/supabase_flutter.dart';

/// Service autentikasi yang membungkus `Supabase.instance.client.auth`.
class AuthService {
  AuthService({this._auth});

  final GoTrueClient? _auth;
  GoTrueClient get _client => _auth ?? Supabase.instance.client.auth;

  /// Pengguna yang sedang terautentikasi saat ini, atau `null` jika belum login.
  User? get currentUser => _client.currentUser;

  /// Stream perubahan status autentikasi dari Supabase secara real-time.
  Stream<AuthState> get authStateChanges => _client.onAuthStateChange;

  /// Masuk menggunakan email dan password.
  Future<AuthResponse> signIn(String email, String password) async {
    try {
      return await _client.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } on AuthException catch (error) {
      throw _mapAuthException(error, fallbackAction: 'masuk ke akun');
    } catch (_) {
      throw Exception(
        'Gagal masuk ke akun. Periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }

  /// Mendaftarkan akun staf baru menggunakan email dan password.
  Future<AuthResponse> signUp(String email, String password) async {
    try {
      return await _client.signUp(
        email: email.trim(),
        password: password,
      );
    } on AuthException catch (error) {
      throw _mapAuthException(error, fallbackAction: 'mendaftarkan akun');
    } catch (_) {
      throw Exception(
        'Gagal mendaftarkan akun. Periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }

  /// Keluar dari sesi autentikasi saat ini.
  Future<void> signOut() async {
    try {
      await _client.signOut();
    } on AuthException catch (error) {
      throw _mapAuthException(error, fallbackAction: 'keluar dari akun');
    } catch (_) {
      throw Exception(
        'Gagal keluar dari akun. Periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }

  Exception _mapAuthException(
    AuthException error, {
    required String fallbackAction,
  }) {
    final code = error.code?.trim().toLowerCase() ?? '';
    final message = error.message.trim();
    final lowerMessage = message.toLowerCase();

    if (code == 'invalid_credentials' ||
        lowerMessage.contains('invalid login credentials') ||
        lowerMessage.contains('invalid email or password')) {
      return Exception(
        'Email atau password salah. Periksa kembali data login Anda.',
      );
    }

    if (code == 'email_not_confirmed' ||
        lowerMessage.contains('email not confirmed')) {
      return Exception(
        'Email belum diverifikasi. Silakan cek kotak masuk email Anda terlebih dahulu.',
      );
    }

    if (code == 'user_already_exists' ||
        code == 'email_exists' ||
        lowerMessage.contains('already registered') ||
        lowerMessage.contains('already exists')) {
      return Exception(
        'Email sudah terdaftar. Silakan masuk menggunakan akun tersebut.',
      );
    }

    if (code == 'weak_password' ||
        lowerMessage.contains('at least 6 characters') ||
        lowerMessage.contains('password should be at least')) {
      return Exception(
        'Password minimal 6 karakter. Gunakan kombinasi password yang lebih kuat.',
      );
    }

    if (code == 'invalid_email' ||
        lowerMessage.contains('invalid email') ||
        lowerMessage.contains('unable to validate email')) {
      return Exception(
        'Format email tidak valid. Periksa kembali alamat email Anda.',
      );
    }

    if (code == 'over_email_send_rate_limit' ||
        code == 'over_request_rate_limit' ||
        error.statusCode == '429' ||
        lowerMessage.contains('rate limit') ||
        lowerMessage.contains('too many requests')) {
      return Exception(
        'Terlalu banyak percobaan. Silakan tunggu beberapa saat lalu coba lagi.',
      );
    }

    if (code == 'signup_disabled' ||
        lowerMessage.contains('signups not allowed')) {
      return Exception(
        'Pendaftaran akun baru saat ini dinonaktifkan oleh administrator.',
      );
    }

    if (code == 'user_banned' || lowerMessage.contains('user is banned')) {
      return Exception(
        'Akun Anda sedang dinonaktifkan. Hubungi administrator gudang.',
      );
    }

    return Exception(
      message.isNotEmpty
          ? 'Gagal $fallbackAction: $message'
          : 'Terjadi kesalahan autentikasi saat $fallbackAction.',
    );
  }
}
