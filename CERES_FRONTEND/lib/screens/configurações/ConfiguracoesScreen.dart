import 'package:flutter/material.dart';
import 'package:teagfafdf/services/api_service.dart';
import 'package:teagfafdf/services/notification_prefs.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/app_page.dart';
import 'package:teagfafdf/widgets/ui.dart';

class ConfiguracoesScreen extends StatefulWidget {
  const ConfiguracoesScreen({super.key});

  @override
  State<ConfiguracoesScreen> createState() => _ConfiguracoesScreenState();
}

class _ConfiguracoesScreenState extends State<ConfiguracoesScreen> {
  String _idioma = 'Português (BR)';
  String _tema = 'Claro';

  @override
  void initState() {
    super.initState();
    NotificationPrefs.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = NotificationPrefs.instance;

    return AppPage(
      title: 'Configurações',
      children: [
        AnimatedBuilder(
          animation: prefs,
          builder: (context, _) => _section(
            'Notificações',
            Icons.notifications_outlined,
            [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ativar notificações'),
                subtitle: const Text('Receber alertas do sistema'),
                value: prefs.enabled,
                onChanged: prefs.setEnabled,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dispositivo offline'),
                subtitle: const Text('Alertar quando um módulo perder conexão'),
                value: prefs.deviceOffline,
                onChanged: prefs.enabled ? prefs.setDeviceOffline : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Válvula aberta por muito tempo'),
                subtitle: const Text('Alertar após 2h com válvula aberta'),
                value: prefs.valveOpen,
                onChanged: prefs.enabled ? prefs.setValveOpen : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _section('Aparência', Icons.palette_outlined, [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tema'),
            trailing: DropdownButton<String>(
              value: _tema,
              underline: const SizedBox(),
              items: ['Claro', 'Escuro', 'Sistema']
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) => setState(() => _tema = v!),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Idioma'),
            trailing: DropdownButton<String>(
              value: _idioma,
              underline: const SizedBox(),
              items: ['Português (BR)', 'English']
                  .map((i) => DropdownMenuItem(value: i, child: Text(i)))
                  .toList(),
              onChanged: (v) => setState(() => _idioma = v!),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _section('Conta', Icons.lock_outline, [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Alterar senha'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showAlterarSenhaDialog(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Sair da conta',
                style: TextStyle(color: AppColors.erro)),
            trailing: const Icon(Icons.logout, color: AppColors.erro),
            onTap: () => _confirmarSaida(context),
          ),
        ]),
        const SizedBox(height: 16),
        Center(
          child: Text('CERES v2.0 — DPESQ · GSEL · IFPE Garanhuns',
              style: TextStyle(fontSize: 12, color: AppColors.textoFraco)),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _section(String title, IconData icon, List<Widget> children) {
    return HoverCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 18, color: AppColors.verdeEscuro),
            const SizedBox(width: 8),
            Text(title,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.marrom,
                    letterSpacing: 0.5)),
          ]),
          const Divider(height: 20),
          ...children,
        ],
      ),
    );
  }

  void _showAlterarSenhaDialog(BuildContext context) {
    final atualCtrl = TextEditingController();
    final novaCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Alterar senha'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: atualCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Senha atual')),
            const SizedBox(height: 12),
            TextField(
                controller: novaCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Nova senha')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              try {
                await ApiService.changePassword(atualCtrl.text, novaCtrl.text);
                if (context.mounted) Navigator.pop(context);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Senha alterada com sucesso!')));
                }
              } catch (e) {
                if (context.mounted) Navigator.pop(context);
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(e.toString())));
                }
              }
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  void _confirmarSaida(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sair da conta'),
        content: const Text('Deseja realmente sair?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.erro),
            onPressed: () {
              ApiService.clearToken();
              Navigator.pop(context);
              Navigator.pushNamedAndRemoveUntil(
                  context, '/login', (route) => false);
            },
            child: const Text('Sair'),
          ),
        ],
      ),
    );
  }
}
