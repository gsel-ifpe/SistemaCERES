// lib/screens/controle/ControleScreen.dart
import 'package:flutter/material.dart';
import 'package:ceres/services/api_service.dart';
import 'package:ceres/theme/app_theme.dart';
import 'package:ceres/widgets/app_page.dart';
import 'package:ceres/widgets/ui.dart';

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
    await _loadDevices(silent: true); // irrigation_mode pode ter mudado
  }

  /// O equipamento selecionado está mandando temperatura de solo no lugar de
  /// umidade. Nesse caso a automação por limite de % não se aplica: o servidor
  /// se recusa a decidir (comparar °C com um limite em % irrigaria por
  /// coincidência numérica) e a decisão fica com a automação local do
  /// equipamento. O controle manual continua valendo.
  bool get _modoTemperatura {
    final d = _devices.firstWhere(
      (d) => (d['device_code'] as String?) == _selectedDeviceCode,
      orElse: () => const <String, dynamic>{},
    );
    return d['irrigation_mode'] == 'temperatura';
  }

  Future<void> _loadDevices({bool silent = false}) async {
    if (!silent) setState(() => _loadingDevices = true);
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
      // Numa atualização de fundo, uma falha de rede não pode apagar a lista
      // que já está na tela: o seletor de dispositivo sumiria sozinho.
      if (mounted && !silent) setState(() => _devices = []);
    } finally {
      if (mounted && !silent) setState(() => _loadingDevices = false);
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
          // Configuração antiga só tem humidity_limit; a faixa equivalente é a
          // mesma que o servidor usa na migração, para a tela não mostrar um
          // valor diferente do que está gravado.
          final limite = (m['humidity_limit'] as num?)?.toDouble() ?? 40.0;
          m['humidity_min'] = (m['humidity_min'] as num?)?.toDouble() ?? limite;
          m['humidity_max'] = (m['humidity_max'] as num?)?.toDouble() ?? limite + 3;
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
    final double humidityMin = line['humidity_min'] as double;
    final double humidityMax = line['humidity_max'] as double;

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

          // Sem umidade em %, o limite abaixo não tem o que comparar. Desligar
          // o controle é mais honesto que deixá-lo mexer numa regra que o
          // servidor vai ignorar.
          if (_modoTemperatura) ...[
            const SizedBox(height: 8),
            _avisoModoTemperatura(),
          ],

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ativar automação'),
            subtitle: Text(_modoTemperatura
                ? 'Indisponível: este equipamento não está medindo umidade'
                : 'O sistema abre e fecha a válvula sozinho, dentro da faixa abaixo'),
            value: automationEnabled && !_modoTemperatura,
            onChanged: _modoTemperatura
                ? null
                : (value) async {
                    try {
                      await ApiService.setAutomation(
                          _selectedDeviceCode!, lineId,
                          enabled: value);
                      if (mounted) {
                        setState(() => line['automation_enabled'] = value);
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text('Erro: $e')));
                      }
                    }
                  },
          ),
          const SizedBox(height: 8),
          Text('Faixa de umidade: ${humidityMin.round()}% a ${humidityMax.round()}%',
              style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: _modoTemperatura
                      ? AppColors.textoFraco
                      : AppColors.texto)),
          // Um RangeSlider, e não dois controles separados: assim é impossível
          // arrastar o máximo para baixo do mínimo, que é a configuração que o
          // servidor recusa por deixar a válvula sem zona morta.
          RangeSlider(
            values: RangeValues(humidityMin, humidityMax),
            min: 10,
            max: 80,
            divisions: 70,
            labels: RangeLabels(
                '${humidityMin.round()}%', '${humidityMax.round()}%'),
            onChanged: (automationEnabled && !_modoTemperatura)
                ? (faixa) {
                    setState(() {
                      _busy = true;
                      line['humidity_min'] = faixa.start;
                      line['humidity_max'] = faixa.end;
                    });
                  }
                : null,
            onChangeEnd: (automationEnabled && !_modoTemperatura)
                ? (faixa) async {
                    // Mínimo e máximo iguais deixariam a válvula sem zona
                    // morta; o servidor recusaria, então corrigimos aqui.
                    final min = faixa.start;
                    final max = faixa.end > faixa.start ? faixa.end : faixa.start + 1;
                    try {
                      await ApiService.setAutomation(
                          _selectedDeviceCode!, lineId,
                          humidityMin: min, humidityMax: max);
                      if (mounted) {
                        setState(() {
                          line['humidity_min'] = min;
                          line['humidity_max'] = max;
                        });
                      }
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
          Text(
              _modoTemperatura
                  ? 'O equipamento decide sozinho quando irrigar. O controle manual acima continua funcionando.'
                  : 'Abre abaixo de ${humidityMin.round()}%, fecha acima de ${humidityMax.round()}%. Entre os dois, mantém como está.',
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textoFraco)),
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

  /// Explica por que a automação por umidade está fora do ar neste
  /// equipamento. Sem isso o controle apareceria desligado sem motivo visível.
  Widget _avisoModoTemperatura() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.alerta.withOpacity(0.10),
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border: Border(
            left: BorderSide(color: AppColors.alerta, width: 3),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.thermostat, size: 18, color: AppColors.alerta),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Este equipamento está enviando temperatura do solo, não '
                'umidade. Um limite em % não tem o que comparar, então a '
                'automação por umidade fica indisponível — quem decide é o '
                'próprio equipamento.',
                style: const TextStyle(
                    fontSize: 12, height: 1.4, color: AppColors.texto),
              ),
            ),
          ],
        ),
      );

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
