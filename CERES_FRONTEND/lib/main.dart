import 'package:flutter/material.dart';
import 'package:ceres/controllers/menu_app_controller.dart';
import 'package:ceres/screens/main/main_screen.dart';
import 'package:provider/provider.dart';
import 'package:ceres/services/api_service.dart';
import 'package:ceres/views/login_view.dart';
import 'package:ceres/controllers/simple_ui_controller.dart';
import 'package:ceres/theme/app_theme.dart';
import 'package:get/get.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CERES — Irrigação Inteligente',
      theme: AppTheme.light,
      initialRoute: '/login',
      // Roteador único: nenhuma tela é construída sem passar pela guarda.
      onGenerateRoute: _gerarRota,
      // Rota desconhecida também cai na guarda, em vez de tela preta.
      onUnknownRoute: _gerarRota,
    );
  }

  /// Monta a rota pedida, exigindo sessão ativa para tudo que não seja login.
  ///
  /// O testemunho de acesso vive apenas em memória (ApiService._token), de
  /// modo que recarregar a página encerra a sessão. O Flutter web, porém,
  /// reabre a rota que estava no endereço: /home voltava a montar a casca do
  /// aplicativo com papel padrão e sem usuário, dando a impressão de sessão
  /// válida. Sem testemunho, toda rota é redirecionada ao login.
  static Route<dynamic> _gerarRota(RouteSettings settings) {
    final autenticado = ApiService.token != null;

    if (settings.name == '/home' && autenticado) {
      final papel = settings.arguments as UserRole? ?? UserRole.user;
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => MenuAppController()..setRole(papel),
            ),
          ],
          child: const MainScreen(),
        ),
      );
    }

    // Login: rota inicial, destino de quem perdeu a sessão e também de
    // qualquer endereço desconhecido.
    return MaterialPageRoute(
      settings: const RouteSettings(name: '/login'),
      builder: (_) {
        Get.put(SimpleUIController());
        return const LoginView();
      },
    );
  }
}
