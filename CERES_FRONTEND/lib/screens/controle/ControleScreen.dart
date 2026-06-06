// lib/screens/controle/ControleScreen.dart
import 'package:flutter/material.dart';
import 'package:teagfafdf/services/api_service.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/app_page.dart';
import 'package:teagfafdf/widgets/ui.dart';

class ControleScreen extends StatefulWidget {
  const ControleScreen({super.key});

  @override
  State<ControleScreen> createState() => _ControleScreenState();
}

class _ControleScreenState extends State<ControleScreen> {
  List<Map<String, dynamic>> _devices = [];
  String? _selectedDeviceCode;
  List<Map<String, dynamic>> _lines = [];
  bool _loadingDevices = true;
  bool _loadingLines = false;
  bool _busy = false; // evita refresh durante interação

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _autoRefresh() async {
    if (_busy) return; // não recarrega enquanto o usuário mexe
    await _loadLines(silent: true);
  }

  Future<void> _loadDevices() async {
    setState(() => _loadingDevices = true);
    try {
      final data = await ApiService.getDevices();
      if (!mounted) return;
      setState(() {
        _devices = data.cast<Map<String, dynamic>>();
        if (_devices.isNotEmpty && _selectedDeviceCode == null) {
          _selectedDeviceCode = (_devices.first['device_code'] as String?) ??
              _devices.first['id'].toString();
          _loadLines();
        }
      });
    } catch (_) {
      if (mounted) setState(() => _devices = []);
    } finally {
      if (mounted) setState(() => _loadingDevices = false);
    }
  }

  Future<void> _loadLines({bool silent = false}) async {
    if (_selectedDeviceCode == null) return;
    if (!silent) setState(() => _loadingLines = true);
    try {
      final data = await ApiService.getValves(_selectedDeviceCode!);
      if (!mounted) return;
      setState(() {
        _lines = data.map<Map<String, dynamic>>((v) {
          final m = Map<String, dynamic>.from(v as Map);
          m['valve_state'] = m['valve_state'] as bool? ?? false;
          m['automation_enabled'] = m['automation_enabled'] as bool? ?? false;
          m['humidity_limit'] = (m['humidity_limit'] as num?)?.toDouble() ?? 40.0;
          m['line_id'] = m['line_id'] as int? ?? 0;
          return m;
        }).toList();
      });
    } catch (_) {
      if (mounted && !silent) setState(() => _lines = []);
    } finally {
      if (mounted && !silent) setState(() => _loadingLines = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Controle',
      onRefresh: _autoRefresh,
      autoRefresh: const Duration(seconds: 15),
      children: [
        if (_loadingDevices)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_devices.isEmpty)
          _info('Nenhum dispositivo cadastrado.')
        else ...[
          HoverCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(children: [
              const Icon(Icons.device_hub,
                  size: 18, color: AppColors.verdeEscuro),
              const SizedBox(width: 10),
              const Text('Dispositivo', style: TextStyle(fontSize: 13)),
              const SizedBox(width: 14),
              Expanded(
                child: DropdownButton<String>(
                  isExpanded: true,
                  underline: const SizedBox(),
                  value: _selectedDeviceCode,
                  items: _devices.map((d) {
                    final id =
                        (d['device_code'] as String?) ?? d['id'].toString();
                    return DropdownMenuItem<String>(
                        value: id, child: Text((d['name'] as String?) ?? id));
                  }).toList(),
                  onChanged: (v) {
                    setState(() => _selectedDeviceCode = v);
                    _loadLines();
                  },
                ),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          if (_loadingLines)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_lines.isEmpty)
            _info('Nenhuma linha configurada para este dispositivo.')
          else
            for (int i = 0; i < _lines.length; i++) ...[
              FadeIn(
                  delay: Duration(milliseconds: 60 * i),
                  child: _buildLineCard(_lines[i])),
              const SizedBox(height: 16),
            ],
        ],
      ],
    );
  }

  Widget _buildLineCard(Map<String, dynamic> line) {
    final int lineId = line['line_id'] as int;
    final bool valveState = line['valve_state'] as bool;
    final bool automationEnabled = line['automation_enabled'] as bool;
    final double humidityLimit = line['humidity_limit'] as double;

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
                  gradient:
                      valveState ? AppColors.gradAgua : null,
                  color: valveState ? null : AppColors.borda,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(Icons.water_drop,
                    color: valveState ? Colors.white : AppColors.textoFraco),
              ),
              const SizedBox(width: 12),
              Text('Linha $lineId',
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.marrom)),
              const Spacer(),
              StatusPill(
                label: valveState ? 'Aberta' : 'Fechada',
                color: valveState ? AppColors.verdeAgua : AppColors.textoFraco,
                icon: valveState ? Icons.water : Icons.water_drop_outlined,
              ),
            ],
          ),
          const Divider(height: 26),
          const Text('Controle Manual',
              style:
                  TextStyle(fontWeight: FontWeight.w600, color: AppColors.marrom)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Abrir / Fechar válvula'),
            value: valveState,
            onChanged: (value) => _confirmCommand(
              context,
              'Deseja ${value ? "abrir" : "fechar"} a válvula da Linha $lineId?',
              () async {
                try {
                  await ApiService.sendValveCommand(
                      _selectedDeviceCode!, lineId, value);
                  if (mounted) setState(() => line['valve_state'] = value);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('Erro: $e')));
                  }
                }
              },
            ),
          ),
          const Divider(height: 26),
          const Text('Configuração de Automação',
              style:
                  TextStyle(fontWeight: FontWeight.w600, color: AppColors.marrom)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ativar automação'),
            subtitle: const Text(
                'Abre a válvula automaticamente quando a umidade fica abaixo do limite'),
            value: automationEnabled,
            onChanged: (value) async {
              try {
                await ApiService.setAutomation(_selectedDeviceCode!, lineId,
                    enabled: value);
                if (mounted) setState(() => line['automation_enabled'] = value);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text('Erro: $e')));
                }
              }
            },
          ),
          const SizedBox(height: 8),
          Text('Limite mínimo de umidade: ${humidityLimit.round()}%',
              style: const TextStyle(fontWeight: FontWeight.w500)),
          Slider(
            value: humidityLimit,
            min: 10,
            max: 80,
            divisions: 14,
            label: '${humidityLimit.round()}%',
            onChanged: automationEnabled
                ? (value) {
                    setState(() {
                      _busy = true;
                      line['humidity_limit'] = value;
                    });
                  }
                : null,
            onChangeEnd: automationEnabled
                ? (value) async {
                    try {
                      await ApiService.setAutomation(
                          _selectedDeviceCode!, lineId,
                          humidityLimit: value);
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text('Erro: $e')));
                      }
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  }
                : null,
          ),
          const Text('Regra: se a umidade < limite → abre a válvula.',
              style: TextStyle(fontSize: 12, color: AppColors.textoFraco)),
        ],
      ),
    );
  }

  void _confirmCommand(
      BuildContext context, String message, Future<void> Function() onConfirm) {
    _busy = true;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar comando'),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () {
                _busy = false;
                Navigator.pop(context);
              },
              child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await onConfirm();
              _busy = false;
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
  }

  Widget _info(String msg) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.borda),
        ),
        child: Text(msg,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textoFraco)),
      );
}
