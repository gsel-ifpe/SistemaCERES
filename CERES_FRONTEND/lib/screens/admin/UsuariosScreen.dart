// lib/screens/admin/UsuariosScreen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:teagfafdf/services/api_service.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/app_page.dart';
import 'package:teagfafdf/widgets/ui.dart';

class UsuariosScreen extends StatefulWidget {
  const UsuariosScreen({super.key});

  @override
  State<UsuariosScreen> createState() => _UsuariosScreenState();
}

class _UsuariosScreenState extends State<UsuariosScreen> {
  List<Map<String, dynamic>> usuarios = [];
  bool _loading = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer =
        Timer.periodic(const Duration(seconds: 20), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final users = await ApiService.getUsers();
      if (!mounted) return;
      setState(() => usuarios = users.cast<Map<String, dynamic>>());
    } catch (_) {
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final temSenhaTemp = usuarios.any((u) => u['must_change_password'] == true);

    return AppPage(
      title: 'Usuários',
      onRefresh: () => _load(silent: true),
      autoRefresh: const Duration(seconds: 20),
      children: [
        SectionTitle(
          'Usuários do sistema',
          icon: Icons.group_outlined,
          trailing: ElevatedButton.icon(
            onPressed: () => _showCriarUsuarioDialog(context),
            icon: const Icon(Icons.person_add, size: 18),
            label: const Text('Novo'),
          ),
        ),
        const SizedBox(height: 14),
        if (temSenhaTemp)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.alerta.withOpacity(0.1),
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: AppColors.alerta.withOpacity(0.3)),
            ),
            child: const Row(children: [
              Icon(Icons.warning_amber_rounded,
                  color: AppColors.alerta, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Há usuários com senha temporária. Eles precisam fazer login para alterá-la.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ]),
          ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (usuarios.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32),
            decoration: BoxDecoration(
              color: AppColors.superficie,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: AppColors.borda),
            ),
            child: const Column(children: [
              Icon(Icons.group_off_outlined,
                  color: AppColors.textoFraco, size: 30),
              SizedBox(height: 10),
              Text('Nenhum usuário cadastrado.',
                  style: TextStyle(color: AppColors.textoFraco)),
            ]),
          )
        else
          for (int i = 0; i < usuarios.length; i++) ...[
            FadeIn(
                delay: Duration(milliseconds: 50 * i),
                child: _buildUsuarioCard(usuarios[i])),
            const SizedBox(height: 14),
          ],
      ],
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Widget _buildUsuarioCard(Map<String, dynamic> u) {
    final bool senhaTemp = u['must_change_password'] == true;
    final String nome = u['name'] ?? '—';
    final String email = u['email'] ?? '—';
    final bool isAdmin = u['role'] == 'administrador';
    final bool isTech = u['role'] == 'tecnico';
    final String criadoEm =
        u['created_at'] != null ? _formatDate(u['created_at']) : '—';

    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: AppColors.gradVerde,
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Text(_initials(nome),
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                      child: Text(nome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.marrom)),
                    ),
                    if (isAdmin) ...[
                      const SizedBox(width: 8),
                      StatusPill(
                          label: 'Admin',
                          color: AppColors.verdeEscuro,
                          icon: Icons.shield),
                    ] else if (isTech) ...[
                      const SizedBox(width: 8),
                      StatusPill(
                          label: 'Técnico',
                          color: AppColors.verdeAgua,
                          icon: Icons.engineering),
                    ],
                  ]),
                  Text(email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textoFraco)),
                ],
              ),
            ),
            if (!isAdmin)
              PopupMenuButton<String>(
                onSelected: (v) => _handleMenuAction(v, u),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                      value: 'resetar_senha', child: Text('Resetar senha')),
                  const PopupMenuItem(
                      value: 'remover',
                      child: Text('Remover',
                          style: TextStyle(color: AppColors.erro))),
                ],
              ),
          ]),
          const Divider(height: 22),
          Row(children: [
            const Icon(Icons.calendar_today, size: 14, color: AppColors.textoFraco),
            const SizedBox(width: 8),
            Text('Criado em $criadoEm',
                style: const TextStyle(fontSize: 12, color: AppColors.textoFraco)),
            const Spacer(),
            Icon(senhaTemp ? Icons.lock_clock : Icons.lock_outline,
                size: 14,
                color: senhaTemp ? AppColors.alerta : AppColors.sucesso),
            const SizedBox(width: 6),
            Text(
              senhaTemp ? 'Senha temporária' : 'Senha definida',
              style: TextStyle(
                  fontSize: 12,
                  color: senhaTemp ? AppColors.alerta : AppColors.sucesso),
            ),
          ]),
        ],
      ),
    );
  }

  void _handleMenuAction(String action, Map<String, dynamic> u) {
    if (action == 'resetar_senha') _showResetarSenhaDialog(context, u);
    if (action == 'remover') _showRemoverDialog(context, u);
  }

  void _showCriarUsuarioDialog(BuildContext context) {
    final nomeCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final senhaCtrl = TextEditingController();
    bool senhaVisivel = false;
    String papel = 'agricultor';

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: const Text('Novo usuário'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: nomeCtrl,
                    decoration: const InputDecoration(labelText: 'Nome completo')),
                const SizedBox(height: 12),
                TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'E-mail')),
                const SizedBox(height: 12),
                TextField(
                  controller: senhaCtrl,
                  obscureText: !senhaVisivel,
                  decoration: InputDecoration(
                    labelText: 'Senha temporária',
                    suffixIcon: IconButton(
                      icon: Icon(senhaVisivel
                          ? Icons.visibility_off
                          : Icons.visibility),
                      onPressed: () =>
                          setStateDialog(() => senhaVisivel = !senhaVisivel),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: papel,
                  decoration: const InputDecoration(labelText: 'Papel'),
                  items: const [
                    DropdownMenuItem(
                        value: 'agricultor', child: Text('Agricultor')),
                    DropdownMenuItem(
                        value: 'tecnico', child: Text('Técnico de campo')),
                  ],
                  onChanged: (v) =>
                      setStateDialog(() => papel = v ?? 'agricultor'),
                ),
                const SizedBox(height: 8),
                Text(
                  papel == 'tecnico'
                      ? 'Técnico pode cadastrar dispositivos no campo.'
                      : 'Agricultor acessa apenas os próprios módulos.',
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textoFraco),
                ),
                const SizedBox(height: 6),
                const Text('O usuário será obrigado a trocar a senha no primeiro login.',
                    style: TextStyle(fontSize: 11, color: AppColors.textoFraco)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () async {
                if (nomeCtrl.text.isEmpty ||
                    emailCtrl.text.isEmpty ||
                    senhaCtrl.text.isEmpty) return;
                Navigator.pop(context);
                try {
                  await ApiService.createUser(
                      name: nomeCtrl.text,
                      email: emailCtrl.text,
                      password: senhaCtrl.text,
                      role: papel);
                  _load(silent: true);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('Erro: $e')));
                  }
                }
              },
              child: const Text('Criar'),
            ),
          ],
        ),
      ),
    );
  }

  void _showResetarSenhaDialog(BuildContext context, Map<String, dynamic> u) {
    final senhaCtrl = TextEditingController();
    bool senhaVisivel = false;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text('Resetar senha — ${u["name"] ?? ""}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                  'Defina uma nova senha temporária. O usuário será obrigado a trocá-la no próximo login.',
                  style: TextStyle(fontSize: 13)),
              const SizedBox(height: 16),
              TextField(
                controller: senhaCtrl,
                obscureText: !senhaVisivel,
                decoration: InputDecoration(
                  labelText: 'Nova senha temporária',
                  suffixIcon: IconButton(
                    icon: Icon(senhaVisivel
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () =>
                        setStateDialog(() => senhaVisivel = !senhaVisivel),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () async {
                if (senhaCtrl.text.isEmpty) return;
                Navigator.pop(context);
                try {
                  await ApiService.resetUserPassword(
                      u['id'].toString(), senhaCtrl.text);
                  _load(silent: true);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('Erro: $e')));
                  }
                }
              },
              child: const Text('Resetar'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRemoverDialog(BuildContext context, Map<String, dynamic> u) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remover usuário'),
        content: Text(
            'Tem certeza que deseja remover "${u["name"]}"?\nEsta ação não pode ser desfeita.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.erro),
            onPressed: () async {
              Navigator.pop(context);
              try {
                await ApiService.deleteUser(u['id'].toString());
                _load(silent: true);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text('Erro: $e')));
                }
              }
            },
            child: const Text('Remover'),
          ),
        ],
      ),
    );
  }

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso);
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    } catch (_) {
      return iso;
    }
  }
}
