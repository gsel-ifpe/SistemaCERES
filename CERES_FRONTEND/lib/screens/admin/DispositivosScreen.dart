// lib/screens/admin/DispositivosScreen.dart
import 'package:flutter/material.dart';
import 'package:teagfafdf/services/api_service.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/app_page.dart';
import 'package:teagfafdf/widgets/ui.dart';

class DispositivosScreen extends StatefulWidget {
  const DispositivosScreen({super.key});

  @override
  State<DispositivosScreen> createState() => _DispositivosScreenState();
}

class _DispositivosScreenState extends State<DispositivosScreen> {
  List<Map<String, dynamic>> dispositivos = [];
  List<Map<String, dynamic>> usuarios = [];
  List<Map<String, dynamic>> descobertos = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  String _fmtDate(dynamic iso) {
    if (iso == null) return '—';
    try {
      final dt = DateTime.parse(iso.toString()).toLocal();
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso.toString();
    }
  }

  Future<void> _loadDevices({bool silent = false}) async {
    if (!silent) setState(() {
      _loading = true;
      _error = null;
    });
    try {
      try {
        final users = await ApiService.getUsers();
        usuarios = users.cast<Map<String, dynamic>>();
      } catch (_) {
        usuarios = [];
      }

      // Dispositivos detectados (enviaram dados, mas sem cadastro)
      try {
        final disc = await ApiService.getDiscoveredDevices();
        descobertos = disc.cast<Map<String, dynamic>>();
      } catch (_) {
        descobertos = [];
      }

      final data = await ApiService.getDevices();
      if (!mounted) return;
      setState(() {
        dispositivos = data.map<Map<String, dynamic>>((d) {
          final owner = d['owner'] as Map<String, dynamic>?;
          return {
            'device_id': d['device_code'] ?? '',
            'nome': d['name'] ?? 'Sem nome',
            'status': d['status'] ?? 'inativo',
            'online': d['online'] == true ||
                d['status'] == 'online' ||
                d['status'] == 'ativo',
            'tipo': d['type'] ?? 'campo',
            'ultima_atualizacao': _fmtDate(d['last_seen']),
            'dono': owner?['name'] ?? 'Sem responsável',
            '_id': d['id'].toString(),
          };
        }).toList();
        _error = null;
      });
    } catch (e) {
      if (mounted && !silent) {
        setState(() => _error = 'Não foi possível carregar os dispositivos.');
      }
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Dispositivos',
      onRefresh: () => _loadDevices(silent: true),
      autoRefresh: const Duration(seconds: 15),
      children: [
        if (descobertos.isNotEmpty) ...[
          _descobertosSection(),
          const SizedBox(height: AppSpacing.lg),
        ],
        SectionTitle(
          'Dispositivos vinculados',
          icon: Icons.devices_other,
          trailing: ElevatedButton.icon(
            onPressed: () => _showVincularDialog(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Vincular'),
          ),
        ),
        const SizedBox(height: 16),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          _info(Icons.wifi_off, _error!, AppColors.erro)
        else if (dispositivos.isEmpty)
          _info(Icons.inbox_outlined,
              'Nenhum dispositivo cadastrado.\nClique em "Vincular" para adicionar.',
              AppColors.textoFraco)
        else
          for (int i = 0; i < dispositivos.length; i++) ...[
            FadeIn(
              delay: Duration(milliseconds: 50 * i),
              child: _buildDispositivoCard(dispositivos[i]),
            ),
            const SizedBox(height: 14),
          ],
      ],
    );
  }

  Widget _info(IconData icon, String msg, Color color) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.borda),
        ),
        child: Column(children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 10),
          Text(msg, textAlign: TextAlign.center, style: TextStyle(color: color)),
        ]),
      );

  Widget _descobertosSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('Detectados — aguardando cadastro',
            icon: Icons.sensors),
        const SizedBox(height: 6),
        const Text(
          'Estes módulos já enviaram dados mas ainda não foram cadastrados. Toque em "Cadastrar".',
          style: TextStyle(fontSize: 12.5, color: AppColors.textoFraco),
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < descobertos.length; i++) ...[
          FadeIn(
            delay: Duration(milliseconds: 50 * i),
            child: _buildDescobertoCard(descobertos[i]),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildDescobertoCard(Map<String, dynamic> d) {
    final code = d['device_code']?.toString() ?? '';
    String visto = '—';
    try {
      final dt = DateTime.parse(d['last_seen'].toString()).toLocal();
      visto =
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {}

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.laranja.withOpacity(0.07),
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.laranja.withOpacity(0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.laranja.withOpacity(0.15),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: const Icon(Icons.wifi_tethering, color: AppColors.laranja),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(code,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.marrom)),
                Text('Último dado às $visto',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textoFraco)),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: () => _showVincularDialog(context, prefillCode: code),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Cadastrar'),
          ),
        ],
      ),
    );
  }

  Widget _typeChip(String tipo) {
    final estufa = tipo == 'estufa';
    final color = estufa ? AppColors.laranja : AppColors.verdeClaro;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(estufa ? Icons.holiday_village : Icons.grass, size: 13, color: color),
        const SizedBox(width: 5),
        Text(estufa ? 'Estufa' : 'Campo',
            style: TextStyle(
                color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _buildDispositivoCard(Map<String, dynamic> d) {
    final online = d['online'] == true;

    return HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: online ? AppColors.gradAgua : null,
                  color: online ? null : AppColors.borda,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(Icons.memory,
                    color: online ? Colors.white : AppColors.textoFraco),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d['nome'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.marrom)),
                    const SizedBox(height: 4),
                    Wrap(spacing: 8, runSpacing: 6, children: [
                      StatusPill(
                        label: online ? 'Online' : 'Offline',
                        color: online ? AppColors.sucesso : AppColors.textoFraco,
                      ),
                      _typeChip(d['tipo']),
                    ]),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) => _handleMenuAction(value, d),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                      value: 'reatribuir', child: Text('Reatribuir a usuário')),
                  const PopupMenuItem(
                      value: 'desvincular',
                      child: Text('Desvincular',
                          style: TextStyle(color: AppColors.erro))),
                ],
              ),
            ],
          ),
          const Divider(height: 24),
          _kv(Icons.tag, 'Código', d['device_id']),
          _kv(Icons.person_outline, 'Responsável', d['dono']),
          _kv(Icons.update, 'Última atualização', d['ultima_atualizacao']),
        ],
      ),
    );
  }

  Widget _kv(IconData icon, String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Icon(icon, size: 15, color: AppColors.textoFraco),
          const SizedBox(width: 8),
          SizedBox(
              width: 140,
              child: Text(k,
                  style: const TextStyle(
                      color: AppColors.textoFraco, fontSize: 13))),
          Expanded(
            child: Text(v,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w500)),
          ),
        ]),
      );

  void _handleMenuAction(String action, Map<String, dynamic> d) {
    if (action == 'reatribuir') {
      _showReatribuirDialog(context, d);
      return;
    }
    if (action == 'desvincular') {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Desvincular dispositivo'),
          content: Text('Deseja desvincular "${d["nome"]}"?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.erro),
              onPressed: () async {
                Navigator.pop(context);
                try {
                  await ApiService.deleteDevice(d['_id']);
                  _loadDevices(silent: true);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('Erro: $e')));
                  }
                }
              },
              child: const Text('Desvincular'),
            ),
          ],
        ),
      );
    }
  }

  void _showVincularDialog(BuildContext context, {String? prefillCode}) {
    final nomeCtrl = TextEditingController();
    final codeCtrl = TextEditingController(text: prefillCode ?? '');
    final localCtrl = TextEditingController();
    String? selectedUserId;
    String tipo = 'campo';
    final lockCode = prefillCode != null;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: const Text('Vincular dispositivo'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nomeCtrl,
                  decoration: const InputDecoration(labelText: 'Nome'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: codeCtrl,
                  readOnly: lockCode,
                  decoration: InputDecoration(
                    labelText: 'Código do dispositivo',
                    suffixIcon: lockCode
                        ? const Icon(Icons.lock_outline, size: 18)
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: localCtrl,
                  decoration: const InputDecoration(labelText: 'Localização'),
                ),
                const SizedBox(height: 14),
                // Seletor de tipo: Campo / Estufa
                Row(children: [
                  Expanded(
                      child: _typeOption('campo', 'Campo', Icons.grass, tipo,
                          (v) => setStateDialog(() => tipo = v))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _typeOption('estufa', 'Estufa',
                          Icons.holiday_village, tipo,
                          (v) => setStateDialog(() => tipo = v))),
                ]),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedUserId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Responsável'),
                  hint: const Text('Atribuir ao admin (padrão)'),
                  items: usuarios
                      .map((u) => DropdownMenuItem<String>(
                            value: u['id'].toString(),
                            child: Text('${u['name'] ?? '-'} (${u['email'] ?? ''})',
                                overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setStateDialog(() => selectedUserId = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () async {
                if (codeCtrl.text.isEmpty) return;
                Navigator.pop(context);
                try {
                  await ApiService.createDevice(
                    nomeCtrl.text,
                    codeCtrl.text,
                    localCtrl.text,
                    userId: selectedUserId,
                    type: tipo,
                  );
                  _loadDevices(silent: true);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('Erro: $e')));
                  }
                }
              },
              child: const Text('Vincular'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _typeOption(String value, String label, IconData icon, String current,
      ValueChanged<String> onPick) {
    final sel = current == value;
    final color = value == 'estufa' ? AppColors.laranja : AppColors.verdeClaro;
    return InkWell(
      onTap: () => onPick(value),
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: sel ? color.withOpacity(0.12) : AppColors.superficie2,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
              color: sel ? color : AppColors.borda, width: sel ? 1.6 : 1),
        ),
        child: Column(children: [
          Icon(icon, color: sel ? color : AppColors.textoFraco),
          const SizedBox(height: 6),
          Text(label,
              style: TextStyle(
                  color: sel ? color : AppColors.textoFraco,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
        ]),
      ),
    );
  }

  void _showReatribuirDialog(BuildContext context, Map<String, dynamic> d) {
    if (usuarios.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Nenhum usuário disponível para atribuição.')));
      return;
    }
    String? selectedUserId;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text('Reatribuir "${d["nome"]}"'),
          content: DropdownButtonFormField<String>(
            initialValue: selectedUserId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Novo responsável'),
            items: usuarios
                .map((u) => DropdownMenuItem<String>(
                      value: u['id'].toString(),
                      child: Text('${u['name'] ?? '-'} (${u['email'] ?? ''})',
                          overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (v) => setStateDialog(() => selectedUserId = v),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: selectedUserId == null
                  ? null
                  : () async {
                      Navigator.pop(context);
                      try {
                        await ApiService.assignDevice(d['_id'], selectedUserId!);
                        _loadDevices(silent: true);
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Erro: $e')));
                        }
                      }
                    },
              child: const Text('Atribuir'),
            ),
          ],
        ),
      ),
    );
  }
}
