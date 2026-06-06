import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:teagfafdf/controllers/menu_app_controller.dart';
import 'package:teagfafdf/services/notification_prefs.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/ui.dart';

class DashboardAlerts extends StatelessWidget {
  const DashboardAlerts({super.key, required this.devices});

  final List<Map<String, dynamic>> devices;

  bool _isOnline(Map<String, dynamic> d) =>
      d['online'] == true || d['status'] == 'online' || d['status'] == 'ativo';

  @override
  Widget build(BuildContext context) {
    final prefs = NotificationPrefs.instance;

    return AnimatedBuilder(
      animation: prefs,
      builder: (context, _) {
        final offline =
            devices.where((d) => !_isOnline(d)).toList();
        final List<Widget> cards = [];

        // 1) Notificações ainda não configuradas
        if (!prefs.configured || !prefs.enabled) {
          cards.add(_AlertTile(
            icon: Icons.notifications_off_outlined,
            color: AppColors.alerta,
            title: 'Notificações desativadas',
            message:
                'Você ainda não configurou os alertas do sistema. Ative para ser avisado sobre falhas e dispositivos offline.',
            actionLabel: 'Configurar',
            onAction: () =>
                context.read<MenuAppController>().changePage(5),
          ));
        }

        // 2) Dispositivos offline (se o alerta correspondente estiver ativo)
        if (prefs.enabled && prefs.deviceOffline && offline.isNotEmpty) {
          final nomes = offline
              .map((d) => d['name'] ?? d['device_code'] ?? 'módulo')
              .take(3)
              .join(', ');
          cards.add(_AlertTile(
            icon: Icons.wifi_off,
            color: AppColors.erro,
            title:
                '${offline.length} dispositivo(s) offline',
            message: nomes +
                (offline.length > 3 ? ' e outros…' : '') +
                ' sem comunicação.',
          ));
        }

        // 3) Tudo certo
        if (cards.isEmpty) {
          cards.add(const _AlertTile(
            icon: Icons.check_circle_outline,
            color: AppColors.sucesso,
            title: 'Tudo funcionando',
            message: 'Nenhum alerta no momento. Todos os módulos operando.',
          ));
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle('Alertas', icon: Icons.notifications_active_outlined),
            const SizedBox(height: 14),
            for (int i = 0; i < cards.length; i++) ...[
              FadeIn(delay: Duration(milliseconds: 60 * i), child: cards[i]),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: color, fontSize: 14)),
                const SizedBox(height: 2),
                Text(message,
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.texto, height: 1.3)),
              ],
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(width: 10),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: color),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
