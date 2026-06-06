// lib/screens/perfil/PerfilScreen.dart
import 'package:flutter/material.dart';
import 'package:teagfafdf/responsive.dart';
import 'package:teagfafdf/services/api_service.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/app_page.dart';

class PerfilScreen extends StatefulWidget {
  const PerfilScreen({super.key});

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  Map<String, dynamic>? _user;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _loading = true);
    try {
      final data = await ApiService.getMe();
      if (mounted) setState(() => _user = data);
    } catch (_) {
      if (mounted) setState(() => _user = ApiService.currentUser);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _initials {
    final name = (_user?['name'] as String?)?.trim() ?? '';
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);
    return AppPage(
      title: 'Perfil',
      children: [
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 60),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              gradient: AppColors.gradVerde,
              borderRadius: BorderRadius.circular(AppRadii.xl),
              boxShadow: AppShadows.soft,
            ),
            child: isDesktop
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _avatar(),
                      const SizedBox(width: 32),
                      Expanded(child: _info()),
                    ],
                  )
                : Column(
                    children: [
                      _avatar(),
                      const SizedBox(height: 24),
                      _info(),
                    ],
                  ),
          ),
      ],
    );
  }

  Widget _avatar() {
    return Column(
      children: [
        Container(
          width: 110,
          height: 110,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withOpacity(0.4), width: 2),
          ),
          child: Text(_initials,
              style: const TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
        ),
        const SizedBox(height: 14),
        TextButton.icon(
          onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Upload de foto em breve.'))),
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          icon: const Icon(Icons.photo_camera_outlined, size: 18),
          label: const Text('Alterar foto'),
        ),
      ],
    );
  }

  Widget _info() {
    final name = _user?['name'] as String? ?? '—';
    final email = _user?['email'] as String? ?? '—';
    final role = _user?['role'] as String? ?? '—';
    final createdAt = _user?['created_at'] as String?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name,
            style: const TextStyle(
                color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.16),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            role == 'administrador' ? 'Administrador do Sistema' : 'Agricultor',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
        const SizedBox(height: 24),
        _tile(Icons.email_outlined, 'E-mail', email),
        if (createdAt != null)
          _tile(Icons.event_outlined, 'Membro desde', _formatDate(createdAt)),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _btn('Editar Perfil', Icons.edit_outlined,
                () => _showEditarPerfilDialog()),
            _btn('Alterar Senha', Icons.lock_outline,
                () => _showAlterarSenhaDialog()),
            _btn('Sair', Icons.logout, () => _confirmarSaida(),
                danger: true),
          ],
        ),
      ],
    );
  }

  Widget _tile(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Icon(icon, color: Colors.white70, size: 18),
          const SizedBox(width: 10),
          SizedBox(
              width: 110,
              child: Text(label,
                  style: const TextStyle(color: Colors.white70, fontSize: 13))),
          Expanded(
            child: Text(value,
                style: const TextStyle(color: Colors.white, fontSize: 13)),
          ),
        ]),
      );

  Widget _btn(String text, IconData icon, VoidCallback onTap,
      {bool danger = false}) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: danger ? AppColors.erro : Colors.white,
        foregroundColor: danger ? Colors.white : AppColors.verdeEscuro,
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(text),
    );
  }

  void _showEditarPerfilDialog() {
    final nomeCtrl =
        TextEditingController(text: _user?['name'] as String? ?? '');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Editar Perfil'),
        content: TextField(
          controller: nomeCtrl,
          decoration: const InputDecoration(labelText: 'Nome'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final novoNome = nomeCtrl.text.trim();
              if (novoNome.isEmpty) return;
              Navigator.pop(context);
              try {
                final updated = await ApiService.updateMe(novoNome);
                if (!mounted) return;
                setState(() => _user = updated);
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Perfil atualizado!')));
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text('Erro: $e')));
                }
              }
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  void _showAlterarSenhaDialog() {
    final atualCtrl = TextEditingController();
    final novaCtrl = TextEditingController();
    bool loading = false;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Alterar Senha'),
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
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: loading
                  ? null
                  : () async {
                      setD(() => loading = true);
                      try {
                        await ApiService.changePassword(
                            atualCtrl.text, novaCtrl.text);
                        if (mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Senha alterada com sucesso!')));
                        }
                      } catch (e) {
                        if (mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text('$e')));
                        }
                      }
                    },
              child: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmarSaida() {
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
                  context, '/login', (r) => false);
            },
            child: const Text('Sair'),
          ),
        ],
      ),
    );
  }

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    } catch (_) {
      return iso;
    }
  }
}
