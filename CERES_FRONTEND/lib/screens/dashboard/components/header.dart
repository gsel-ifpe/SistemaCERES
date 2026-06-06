import 'package:teagfafdf/controllers/menu_app_controller.dart';
import 'package:teagfafdf/responsive.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:teagfafdf/services/api_service.dart';
import 'package:teagfafdf/theme/app_theme.dart';

class Header extends StatelessWidget {
  const Header({Key? key, this.title}) : super(key: key);

  /// Título opcional da tela (ex.: "Monitoramento").
  final String? title;

  String _firstName() {
    final name = ApiService.currentUser?['name'] as String?;
    if (name == null || name.trim().isEmpty) return '';
    return name.trim().split(RegExp(r'\s+')).first;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);
    final first = _firstName();

    return Row(
      children: [
        if (!isDesktop)
          IconButton(
            icon: const Icon(Icons.menu, color: AppColors.verdeEscuro),
            onPressed: context.read<MenuAppController>().controlMenu,
          ),
        if (!isDesktop)
          Image.asset(
            'assets/assinaturaHor/Assinatura_Horizontal-Ceres-1.png',
            height: 38,
            fit: BoxFit.contain,
          ),
        if (isDesktop)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title ?? (first.isEmpty ? 'Bem-vindo' : 'Olá, $first 👋'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.marrom,
                  ),
                ),
                Text(
                  'Sistema de irrigação inteligente',
                  style: TextStyle(
                      fontSize: 12.5, color: AppColors.textoFraco),
                ),
              ],
            ),
          )
        else
          const Spacer(),
        const ProfileCard(),
      ],
    );
  }
}

class ProfileCard extends StatefulWidget {
  const ProfileCard({Key? key}) : super(key: key);

  @override
  State<ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends State<ProfileCard> {
  bool _hover = false;

  String get _name {
    final n = (ApiService.currentUser?['name'] as String?)?.trim();
    return (n == null || n.isEmpty) ? 'Usuário' : n;
  }

  String get _initials {
    final parts = _name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  void _showProfileMenu() async {
    final menu = context.read<MenuAppController>();
    final email = (ApiService.currentUser?['email'] as String?)?.trim();

    final RenderBox button = context.findRenderObject() as RenderBox;
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final position = RelativeRect.fromRect(
      Rect.fromPoints(
        button.localToGlobal(Offset.zero, ancestor: overlay),
        button.localToGlobal(button.size.bottomRight(Offset.zero),
            ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );

    final selected = await showMenu<String>(
      context: context,
      position: position,
      items: [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, color: AppColors.marrom)),
              const SizedBox(height: 2),
              Text(email?.isNotEmpty == true ? email! : '-',
                  style: const TextStyle(
                      color: AppColors.textoFraco, fontSize: 12)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
            value: 'profile',
            child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.person_outline, size: 20),
                title: Text('Gerenciar conta'))),
        if (menu.hasSettings)
          const PopupMenuItem<String>(
              value: 'settings',
              child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.settings_outlined, size: 20),
                  title: Text('Configurações'))),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
            value: 'logout',
            child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.logout, size: 20, color: AppColors.erro),
                title: Text('Sair', style: TextStyle(color: AppColors.erro)))),
      ],
    );

    if (mounted) _handleMenuSelection(context, selected);
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: _showProfileMenu,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: _hover ? AppColors.superficie2 : Colors.transparent,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
                color: _hover ? AppColors.borda : Colors.transparent),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  gradient: AppColors.gradVerde,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  _initials,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14),
                ),
              ),
              if (!Responsive.isMobile(context)) ...[
                const SizedBox(width: 10),
                Text(
                  _name.split(RegExp(r'\s+')).first,
                  style: const TextStyle(
                      color: AppColors.texto, fontWeight: FontWeight.w500),
                ),
                const Icon(Icons.keyboard_arrow_down,
                    color: AppColors.textoFraco),
                const SizedBox(width: 4),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

void _handleMenuSelection(BuildContext context, String? selected) {
  if (selected == null) return;
  final menuController = context.read<MenuAppController>();

  switch (selected) {
    case 'profile':
      menuController.changePage(menuController.profileIndex);
      break;
    case 'settings':
      menuController.changePage(menuController.settingsIndex);
      break;
    case 'logout':
      ApiService.clearToken();
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
      break;
  }
}
