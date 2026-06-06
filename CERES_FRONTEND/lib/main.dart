import 'package:flutter/material.dart';
import 'package:teagfafdf/controllers/menu_app_controller.dart';
import 'package:teagfafdf/screens/main/main_screen.dart';
import 'package:provider/provider.dart';
import 'package:teagfafdf/views/login_view.dart';
import 'package:teagfafdf/controllers/simple_ui_controller.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:get/get.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
  debugShowCheckedModeBanner: false,
  title: 'CERES — Irrigação Inteligente',
  theme: AppTheme.light,
  // 🔹 Rota inicial agora é o Login
  initialRoute: '/login',
  routes: {
  '/login': (context) {
    Get.put(SimpleUIController());
    return const LoginView();
  },
 '/home': (context) {
  final role = ModalRoute.of(context)!.settings.arguments as UserRole? ?? UserRole.user;
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (context) => MenuAppController()..setRole(role),
      ),
    ],
    child: const MainScreen(),
  );
},
},
);
  }
}
