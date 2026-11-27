import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'home_screen.dart';
import 'login_screen.dart';

/// Gerbang autentikasi yang menentukan tampilan berdasarkan sesi aktif.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final currentUser = authProvider.user;

    if (currentUser != null) {
      return HomeScreen(key: ValueKey<String>(currentUser.id));
    }

    return const LoginScreen();
  }
}
