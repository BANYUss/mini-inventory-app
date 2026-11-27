import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/mutation_provider.dart';
import 'providers/product_provider.dart';
import 'screens/auth_gate.dart';
import 'services/auth_service.dart';
import 'services/product_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');

  final supabaseUrl = dotenv.env['SUPABASE_URL']?.trim();
  final supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY']?.trim();

  if (supabaseUrl == null ||
      supabaseUrl.isEmpty ||
      supabaseAnonKey == null ||
      supabaseAnonKey.isEmpty) {
    throw StateError(
      'Konfigurasi .env tidak lengkap: SUPABASE_URL dan SUPABASE_ANON_KEY wajib diisi.',
    );
  }

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );

  runApp(const MiniInventoryApp());
}

class MiniInventoryApp extends StatelessWidget {
  const MiniInventoryApp({
    super.key,
    this.productService,
    this.authService,
  });

  final ProductService? productService;
  final AuthService? authService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: <SingleChildWidget>[
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(authService: authService),
        ),
        ChangeNotifierProvider<ProductProvider>(
          create: (_) => ProductProvider(productService: productService),
        ),
        ChangeNotifierProvider<MutationProvider>(
          create: (_) => MutationProvider(productService: productService),
        ),
      ],
      child: MaterialApp(
        title: 'Mini Inventory ERP',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AuthGate(),
      ),
    );
  }
}
