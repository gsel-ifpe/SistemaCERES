// lib/screens/monitoramento/MonitoramentoScreen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ceres/services/api_service.dart';
import 'package:ceres/services/realtime_service.dart';
import 'package:ceres/theme/app_theme.dart';
import 'package:ceres/widgets/app_page.dart';
import 'package:ceres/widgets/ui.dart';

class MonitoramentoScreen extends StatefulWidget {
  const MonitoramentoScreen({super.key});

  @override
  State<MonitoramentoScreen> createState() => _MonitoramentoScreenState();
}

class _MonitoramentoScreenState extends State<MonitoramentoScreen> {
  List<Map<String, dynamic>> _devices = [];
  String? _selectedDeviceId;
  List<dynamic> _readings = [];
  bool _loadingDevices = true;
  bool _loadingReadings = false;

  StreamSubscription? _rtSub;
  String? _subscribedId;
  bool _liveReceived = false;

  @override
  void initState() {
    super.initState();
    _rtSub = RealtimeService.instance.stream.listen(_onTelemetry);
    _loadDevices();
  }

  @override
  void dispose() {
    _rtSub?.cancel();
    if (_subscribedId != null) {
      RealtimeService.instance.unsubscribe(_subscribedId!);
    }
    super.dispose();
  }

  void _subscribeRealtime(String? id) {
    if (id == null || _subscribedId == id) return;
    if (_subscribedId != null) {
      RealtimeService.instance.unsubscribe(_subscribedId!);
    }
    RealtimeService.instance.subscribe(id);
    _subscribedId = id;
  }

  // Recebe a telemetria ao vivo e atualiza a tela sem polling.
  void _onTelemetry(Map<String, dynamic> ev) {
    final dev = ev['device_id']?.toString();
    if (!mounted || dev == null || dev != _selectedDeviceId) return;
    final readTime =
        ev['read_time']?.toString() ?? DateTime.now().toUtc().toIso8601String();
    final lines = (ev['lines'] as List?) ?? [];
    final synth = <Map<String, dynamic>>[];
    for (final l in lines) {
      final m = Map<String, dynamic>.from(l as Map);
      synth.add({
        'sensor_type': 'umidade_media',
        'value': m['avg_humidity'],
        'unit': '%',
        'read_time': readTime,
        'line_id': m['line_id'],
      });
      for (final s in (m['sensors'] as List?) ?? []) {
        final sm = Map<String, dynamic>.from(s as Map);
        synth.add({
          'sensor_type': 'umidade',
          'value': sm['humidity'],
          'unit': '%',
          'read_time': readTime,
          'line_id': m['line_id'],
          'sensor_id': sm['sensor_id'],
        });
      }
    }
    setState(() {
      _readings = synth;
      _liveReceived = true;
      for (final d in _devices) {
        if ((d['device_code'] ?? d['id'].toString()) == _selectedDeviceId) {
          d['online'] = true;
          d['status'] = 'online';
          d['last_seen'] = readTime;
          if (ev['rtc_synced'] != null) d['rtc_synced'] = ev['rtc_synced'];
          final c = ev['connectivity'];
          if (c is Map) {
            if (c['wifi'] != null) d['wifi'] = c['wifi'];
            if (c['aws'] != null) d['aws'] = c['aws'];
          }
        }
      }
    });
  }

  Future<void> _refresh() async {
    await _refreshDeviceStatus();
    await _loadReadings(silent: true);
  }

  Future<void> _refreshDeviceStatus() async {
    try {
      final data = await ApiService.getDevices();
      if (!mounted) return;
      setState(() => _devices = data.cast<Map<String, dynamic>>());
    } catch (_) {}
  }

  Future<void> _loadDevices() async {
    setState(() => _loadingDevices = true);
    try {
      final data = await ApiService.getDevices();
      if (!mounted) return;
      setState(() {
        _devices = data.cast<Map<String, dynamic>>();
        if (_devices.isNotEmpty && _selectedDeviceId == null) {
          _selectedDeviceId =
              _devices.first['device_code'] ?? _devices.first['id'].toString();
          _loadReadings();
          _subscribeRealtime(_selectedDeviceId);
        }
      });
    } catch (_) {
      if (mounted) setState(() => _devices = []);
    } finally {
      if (mounted) setState(() => _loadingDevices = false);
    }
  }

  Future<void> _loadReadings({bool silent = false}) async {
    if (_selectedDeviceId == null) return;
    if (!silent) setState(() => _loadingReadings = true);
    try {
      final data =
          await ApiService.getRecentSensors(_selectedDeviceId!, limit: 30);
      if (!mounted) return;
      setState(() => _readings = data);
    } catch (_) {
      if (mounted && !silent) setState(() => _readings = []);
    } finally {
      if (mounted && !silent) setState(() => _loadingReadings = false);
    }
  }

  Map<String, dynamic> get _latestBySensorType {
    final Map<String, dynamic> latest = {};
    for (final r in _readings) {
      final type = r['sensor_type'] as String? ?? 'desconhecido';
      latest.putIfAbsent(type, () => r);
    }
    return latest;
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Monitoramento',
      onRefresh: _refresh,
      autoRefresh: const Duration(seconds: 30),
      children: [
        if (_loadingDevices)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_devices.isEmpty)
          _info(Icons.inbox_outlined, 'Nenhum dispositivo cadastrado.')
        else ...[
          _deviceSelector(),
          const SizedBox(height: 18),
          _buildDeviceStatus(),
          const SizedBox(height: 22),
          SectionTitle('Leituras em tempo real',
              icon: Icons.sensors,
              trailing: _liveReceived
                  ? const _LiveDot()
                  : (_loadingReadings
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const SizedBox.shrink())),
          const SizedBox(height: 14),
          if (_readings.isEmpty)
            _info(Icons.satellite_alt_outlined,
                'Nenhuma leitura recebida ainda.\nLigue o simulador e envie dados para este dispositivo.')
          else
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth < 600 ? 1 : (c.maxWidth < 1000 ? 2 : 3);
              final cards = _buildSensorCards();
              return GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                shrinkWrap: true,
                itemCount: cards.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  mainAxisExtent: 120,
                ),
                itemBuilder: (_, i) =>
                    FadeIn(delay: Duration(milliseconds: 40 * i), child: cards[i]),
              );
            }),
        ],
      ],
    );
  }

  Widget _deviceSelector() => HoverCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(children: [
          const Icon(Icons.device_hub, size: 18, color: AppColors.verdeEscuro),
          const SizedBox(width: 10),
          const Text('Dispositivo', style: TextStyle(fontSize: 13)),
          const SizedBox(width: 14),
          Expanded(
            child: DropdownButton<String>(
              isExpanded: true,
              underline: const SizedBox(),
              value: _selectedDeviceId,
              items: _devices.map((d) {
                final id = (d['device_code'] as String?) ?? d['id'].toString();
                final nome = d['name'] ?? id;
                return DropdownMenuItem(value: id, child: Text('$nome ($id)'));
              }).toList(),
              onChanged: (v) {
                setState(() {
                  _selectedDeviceId = v;
                  _liveReceived = false;
                });
                _loadReadings();
                _subscribeRealtime(v);
              },
            ),
          ),
        ]),
      );

  Widget _buildDeviceStatus() {
    final device = _devices.firstWhere(
      (d) => (d['device_code'] ?? d['id'].toString()) == _selectedDeviceId,
      orElse: () => {},
    );
    if (device.isEmpty) return const SizedBox.shrink();

    final online = device['online'] == true ||
        device['status'] == 'ativo' ||
        device['status'] == 'online';
    final rawSeen = device['last_seen'] ?? device['updated_at'];
    final updatedAt = rawSeen != null ? _formatTs(rawSeen.toString()) : '—';

    final rtc = device['rtc_synced'] as bool?;
    final wifi = device['wifi'] as bool?;
    final aws = device['aws'] as bool?;
    final hasConn = rtc != null || wifi != null || aws != null;

    return HoverCard(
      gradient: online ? AppColors.gradVerde : null,
      color: online ? null : AppColors.superficie,
      border: !online,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: (online ? Colors.white : AppColors.verdeClaro)
                      .withOpacity(0.18),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(online ? Icons.cloud_done : Icons.cloud_off,
                    color: online ? Colors.white : AppColors.textoFraco),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_selectedDeviceId ?? '—',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: online ? Colors.white : AppColors.marrom)),
                    const SizedBox(height: 2),
                    Text('Última atualização: $updatedAt',
                        style: TextStyle(
                            fontSize: 12,
                            color: online
                                ? Colors.white.withOpacity(0.8)
                                : AppColors.textoFraco)),
                  ],
                ),
              ),
              StatusPill(
                label: online ? 'Online' : 'Offline',
                color: online ? Colors.white : AppColors.textoFraco,
              ),
            ],
          ),
          if (hasConn) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _connChip('RTC', rtc, online),
              _connChip('Wi-Fi', wifi, online),
              _connChip('AWS', aws, online),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _connChip(String label, bool? v, bool online) {
    if (v == null) return const SizedBox.shrink();
    final ok = v == true;
    final base = online ? Colors.white : (ok ? AppColors.sucesso : AppColors.erro);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: base.withOpacity(online ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: base.withOpacity(0.4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(ok ? Icons.check_circle : Icons.cancel, size: 12, color: base),
        const SizedBox(width: 5),
        Text(label,
            style: TextStyle(
                fontSize: 11, color: base, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  String _fmtNum(dynamic v) {
    final d = v is num ? v.toDouble() : double.tryParse('$v');
    return d != null ? d.toStringAsFixed(1) : '$v';
  }

  List<Widget> _buildSensorCards() {
    return _latestBySensorType.entries.map((entry) {
      final type = entry.key;
      final reading = entry.value as Map<String, dynamic>;
      final value = _fmtNum(reading['value']);
      final unit = reading['unit'] ?? '';
      final ts = reading['read_time'] ?? reading['timestamp'] ?? '';
      final media = type == 'umidade_media';
      final label = media ? 'Umidade média' : 'Umidade';

      return HoverCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: AppColors.gradAgua,
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Icon(media ? Icons.water : Icons.water_drop,
                  color: Colors.white, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textoFraco)),
                  Text('$value$unit',
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AppColors.marrom)),
                  if (ts.toString().isNotEmpty)
                    Text(_formatTs(ts.toString()),
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textoFraco)),
                ],
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _info(IconData icon, String msg) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.borda),
        ),
        child: Column(children: [
          Icon(icon, color: AppColors.textoFraco, size: 30),
          const SizedBox(height: 10),
          Text(msg,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textoFraco)),
        ]),
      );

  /// Dia e hora do instante informado, sem segundos (ex.: "10/08 12:37").
  ///
  /// O dia importa: as leituras carimbam o relógio do próprio equipamento
  /// (payload.timestamp), enquanto "Última atualização" carimba o relógio do
  /// servidor (last_seen). Sem a data, um RTC defasado passa despercebido.
  String _formatTs(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      String dois(int n) => n.toString().padLeft(2, '0');
      return '${dois(dt.day)}/${dois(dt.month)} ${dois(dt.hour)}:${dois(dt.minute)}';
    } catch (_) {
      return iso;
    }
  }
}

class _LiveDot extends StatefulWidget {
  const _LiveDot();
  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      FadeTransition(
        opacity: Tween(begin: 0.3, end: 1.0).animate(_c),
        child: Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
              color: AppColors.sucesso, shape: BoxShape.circle),
        ),
      ),
      const SizedBox(width: 6),
      const Text('ao vivo',
          style: TextStyle(fontSize: 12, color: AppColors.sucesso)),
    ]);
  }
}
