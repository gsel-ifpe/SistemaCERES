import 'package:teagfafdf/controllers/menu_app_controller.dart';
import 'package:teagfafdf/responsive.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// 🔹 Telas do usuário comum
import 'package:teagfafdf/screens/dashboard/dashboard_screen.dart';
import 'package:teagfafdf/screens/monitoramento/MonitoramentoScreen.dart';
import 'package:teagfafdf/screens/historico/HistoricoScreen.dart';
import 'package:teagfafdf/screens/controle/ControleScreen.dart';
import 'package:teagfafdf/screens/perfil/PerfilScreen.dart';
import 'package:teagfafdf/screens/configurações/ConfiguracoesScreen.dart';

// 🔹 Telas do admin
import 'package:teagfafdf/screens/admin/AdminDashboardScreen.dart';
import 'package:teagfafdf/screens/admin/DispositivosScreen.dart';
import 'package:teagfafdf/screens/admin/UsuariosScreen.dart';

import 'components/side_menu.dart';

class MainScreen extends StatelessWidget {
  const MainScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MenuAppController>();
    final isDesktop = Responsive.isDesktop(context);

    // 🔹 Cada role tem seu próprio conjunto de telas
    // A ordem aqui deve bater com os índices definidos no SideMenu
    final userScreens = [
      DashboardScreen(),       // index 0
      MonitoramentoScreen(),   // index 1
      HistoricoScreen(),       // index 2
      ControleScreen(),        // index 3
      PerfilScreen(),          // index 4
      ConfiguracoesScreen(),   // index 5
    ];

    final adminScreens = [
  AdminDashboardScreen(),  // index 0
  DispositivosScreen(),    // index 1
  UsuariosScreen(),        // index 2
  PerfilScreen(),          // index 3
];

    // 🔹 Técnico: foco em instalar/cadastrar e verificar telemetria
    final techScreens = [
  DispositivosScreen(),    // index 0
  MonitoramentoScreen(),   // index 1
  PerfilScreen(),          // index 2
];

    final screens = controller.isAdmin
        ? adminScreens
        : (controller.isTech ? techScreens : userScreens);

    // Garante que o índice nunca ultrapasse o tamanho da lista ativa
    final safeIndex = controller.selectedIndex.clamp(0, screens.length - 1);

    return Scaffold(
      key: context.read<MenuAppController>().scaffoldKey,
      drawer: isDesktop ? null : const SizedBox(width: 280, child: SideMenu()),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isDesktop)
            SizedBox(
              width: Responsive.isTablet(context) ? 240 : 280,
              child: const SideMenu(),
            ),
          Expanded(
            child: IndexedStack(
              index: safeIndex,
              children: screens,
            ),
          ),
        ],
      ),
    );
  }
}
