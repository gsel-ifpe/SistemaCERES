import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:teagfafdf/controllers/menu_app_controller.dart';
import 'package:provider/provider.dart';
import 'package:teagfafdf/responsive.dart';
import 'package:teagfafdf/theme/app_theme.dart';

class SideMenu extends StatelessWidget {
  const SideMenu({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MenuAppController>();

    final List<_MenuItem> items;
    if (controller.isAdmin) {
      items = const [
        _MenuItem(0, 'Painel', 'assets/icons/menu_dashboard.svg'),
        _MenuItem(1, 'Dispositivos', 'assets/icons/bezier2.svg'),
        _MenuItem(2, 'Usuários', 'assets/icons/menu_profile.svg'),
        _MenuItem(3, 'Perfil', 'assets/icons/person-fill.svg'),
      ];
    } else if (controller.isTech) {
      items = const [
        _MenuItem(0, 'Dispositivos', 'assets/icons/bezier2.svg'),
        _MenuItem(1, 'Monitoramento', 'assets/icons/humidity-low-outline.svg'),
        _MenuItem(2, 'Perfil', 'assets/icons/person-fill.svg'),
      ];
    } else {
      items = const [
        _MenuItem(0, 'Dashboard', 'assets/icons/menu_dashboard.svg'),
        _MenuItem(1, 'Monitoramento', 'assets/icons/humidity-low-outline.svg'),
        _MenuItem(2, 'Histórico', 'assets/icons/menu_tran.svg'),
        _MenuItem(3, 'Controle', 'assets/icons/faucet-solid-full.svg'),
        _MenuItem(4, 'Perfil', 'assets/icons/person-fill.svg'),
        _MenuItem(5, 'Configurações', 'assets/icons/menu_setting.svg'),
      ];
    }
    final String? roleLabel = controller.isAdmin
        ? 'ADMINISTRADOR'
        : (controller.isTech ? 'TÉCNICO DE CAMPO' : null);

    return Container(
      decoration: const BoxDecoration(gradient: AppColors.gradVerde),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Logo ──
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.branco,
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.18),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Image.asset(
                  'assets/assinaturaVer/Assinatura_Vertical-Ceres-1.png',
                  height: 96,
                ),
              ),
            ),

            if (roleLabel != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 16, 20, 6),
                child: Text(
                  roleLabel,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.8,
                    color: AppColors.verdeAgua,
                  ),
                ),
              )
            else
              const SizedBox(height: 10),

            // ── Itens ──
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final item in items)
                    _NavTile(
                      item: item,
                      selected: controller.selectedIndex == item.index,
                      onTap: () {
                        controller.changePage(item.index);
                        if (Responsive.isMobile(context)) Navigator.pop(context);
                      },
                    ),
                ],
              ),
            ),

            // ── Rodapé ──
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.verdeAgua,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'CERES · v2.0',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.6),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuItem {
  final int index;
  final String title;
  final String svgSrc;
  const _MenuItem(this.index, this.title, this.svgSrc);
}

class _NavTile extends StatefulWidget {
  const _NavTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _MenuItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final bg = selected
        ? Colors.white.withOpacity(0.16)
        : (_hover ? Colors.white.withOpacity(0.07) : Colors.transparent);
    final fg = selected ? Colors.white : Colors.white.withOpacity(0.72);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Row(
            children: [
              // Indicador lateral animado
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 4,
                height: selected ? 22 : 0,
                decoration: BoxDecoration(
                  color: AppColors.laranja,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 10),
              SvgPicture.asset(
                widget.item.svgSrc,
                height: 18,
                colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
              ),
              const SizedBox(width: 14),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  color: fg,
                  fontSize: 14.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
                child: Text(widget.item.title),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
