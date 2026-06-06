// lib/screens/historico/HistoricoScreen.dart
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:teagfafdf/services/api_service.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/app_page.dart';
import 'package:teagfafdf/widgets/ui.dart';
import 'package:teagfafdf/utils/graph_export.dart';

class HistoricoScreen extends StatefulWidget {
  const HistoricoScreen({super.key});

  @override
  State<HistoricoScreen> createState() => _HistoricoScreenState();
}

class _HistoricoScreenState extends State<HistoricoScreen> {
  final GlobalKey _chartKey = GlobalKey();

  List<Map<String, dynamic>> _devices = [];
  String? _selectedDeviceId;
  String _sensorType = 'umidade_media'; // umidade_media | umidade
  // Seleção de linha: 'media' (média geral do campo) | 'todas' | 'L<n>'
  String _lineSel = 'media';
  // Agrupamento dos pontos: 'auto' | 'hora' | 'dia' | 'semana'
  String _groupBy = 'auto';
  String _preset = '24h'; // 1h | 6h | 24h | 7d | custom
  DateTime? _start;
  DateTime? _end;

  List<dynamic> _historico = [];
  bool _loadingDevices = true;
  bool _loadingHistory = false;
  bool _downloading = false;

  static const _lineColors = [
    AppColors.verdeEscuro,
    AppColors.laranja,
    AppColors.verdeAgua,
    AppColors.verdeClaro,
    AppColors.marrom,
    Color(0xFF3E7CB1),
    Color(0xFF9B5DE5),
    Color(0xFFE8A13A),
    Color(0xFF2A9D8F),
  ];

  @override
  void initState() {
    super.initState();
    _computeRange();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    setState(() => _loadingDevices = true);
    try {
      final data = await ApiService.getDevices();
      if (!mounted) return;
      setState(() {
        _devices = data.cast<Map<String, dynamic>>();
        if (_selectedDeviceId == null && _devices.isNotEmpty) {
          _selectedDeviceId =
              _devices.first['device_code'] ?? _devices.first['id'].toString();
          _fetchHistory();
        }
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingDevices = false);
    }
  }

  void _computeRange() {
    final now = DateTime.now().toUtc();
    switch (_preset) {
      case '1h':
        _start = now.subtract(const Duration(hours: 1));
        _end = now;
        break;
      case '6h':
        _start = now.subtract(const Duration(hours: 6));
        _end = now;
        break;
      case '24h':
        _start = now.subtract(const Duration(hours: 24));
        _end = now;
        break;
      case '7d':
        _start = now.subtract(const Duration(days: 7));
        _end = now;
        break;
    }
  }

  Future<void> _autoRefresh() async {
    if (_preset != 'custom') _computeRange();
    await _fetchHistory(silent: true);
  }

  Future<void> _fetchHistory({bool silent = false}) async {
    if (_selectedDeviceId == null) return;
    if (!silent) setState(() => _loadingHistory = true);
    try {
      final data = await ApiService.getSensorHistory(
        _selectedDeviceId!,
        start: _start,
        end: _end,
      );
      if (!mounted) return;
      setState(() => _historico = data);
    } catch (_) {
      if (mounted && !silent) setState(() => _historico = []);
    } finally {
      if (mounted && !silent) setState(() => _loadingHistory = false);
    }
  }

  Map<String, dynamic>? get _selectedDevice {
    for (final d in _devices) {
      if ((d['device_code'] ?? d['id'].toString()) == _selectedDeviceId) {
        return d;
      }
    }
    return null;
  }

  bool _inRange(dynamic r) {
    if (_start == null || _end == null) return true;
    final ts = DateTime.tryParse((r['read_time'] ?? r['timestamp'] ?? '').toString());
    if (ts == null) return true;
    final u = ts.toUtc();
    return !u.isBefore(_start!) && !u.isAfter(_end!);
  }

  /// lineId -> (tsIso -> valor médio) considerando sensor + período.
  Map<int, Map<String, double>> _seriesByLine() {
    final Map<int, Map<String, List<double>>> acc = {};
    for (final r in _historico) {
      if (r['sensor_type'] != _sensorType) continue;
      if (!_inRange(r)) continue;
      final line = (r['line_id'] as num?)?.toInt() ?? 0;
      final ts = (r['read_time'] ?? r['timestamp'] ?? '').toString();
      final v = r['value'];
      final d = v is num ? v.toDouble() : double.tryParse('$v');
      if (d == null) continue;
      acc.putIfAbsent(line, () => {}).putIfAbsent(ts, () => []).add(d);
    }
    return acc.map((line, m) => MapEntry(
        line,
        m.map((ts, list) =>
            MapEntry(ts, list.reduce((a, b) => a + b) / list.length))));
  }

  /// Média geral do campo/estufa: média de todas as linhas por instante.
  Map<String, double> _mediaGeralSeries(Map<int, Map<String, double>> byLine) {
    final Map<String, List<double>> acc = {};
    byLine.forEach((_, m) =>
        m.forEach((ts, v) => acc.putIfAbsent(ts, () => []).add(v)));
    return acc.map(
        (ts, list) => MapEntry(ts, list.reduce((a, b) => a + b) / list.length));
  }

  List<int> get _availableLines {
    final s = _seriesByLine().keys.toList()..sort();
    return s;
  }

  /// Séries a exibir: lista de (rótulo, dados chave→valor) conforme a seleção,
  /// já agregadas pelo intervalo escolhido (hora/dia/semana).
  List<(String, Map<String, double>)> _displaySeries() {
    final byLine = _seriesByLine();
    List<(String, Map<String, double>)> raw;
    if (_lineSel == 'media') {
      final m = _mediaGeralSeries(byLine);
      raw = m.isEmpty ? [] : [('Média do campo', m)];
    } else if (_lineSel == 'todas') {
      final lines = byLine.keys.toList()..sort();
      raw = [for (final l in lines) ('Linha $l', byLine[l]!)];
    } else {
      final n = int.tryParse(_lineSel.substring(1));
      raw = (n != null && byLine.containsKey(n))
          ? [('Linha $n', byLine[n]!)]
          : [];
    }
    return [for (final s in raw) (s.$1, _bucket(s.$2))];
  }

  /// Resolve 'auto' para um intervalo concreto conforme o período.
  String _effectiveGroup() {
    if (_groupBy != 'auto') return _groupBy;
    final h = (_start != null && _end != null)
        ? _end!.difference(_start!).inHours
        : 24;
    if (h <= 6) return 'bruto';
    if (h <= 72) return 'hora';
    if (h <= 24 * 45) return 'dia';
    return 'semana';
  }

  String _bucketKey(String iso, String group) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    String two(int n) => n.toString().padLeft(2, '0');
    final ymd = '${dt.year}-${two(dt.month)}-${two(dt.day)}';
    switch (group) {
      case 'hora':
        return '${ymd}T${two(dt.hour)}';
      case 'dia':
        return ymd;
      case 'semana':
        final monday = dt.subtract(Duration(days: dt.weekday - 1));
        return '${monday.year}-${two(monday.month)}-${two(monday.day)}';
      default:
        return iso; // bruto
    }
  }

  /// Reagrega uma série (chave→valor) pelo intervalo efetivo.
  Map<String, double> _bucket(Map<String, double> raw) {
    final g = _effectiveGroup();
    if (g == 'bruto') return raw;
    final Map<String, List<double>> acc = {};
    raw.forEach((ts, v) {
      acc.putIfAbsent(_bucketKey(ts, g), () => []).add(v);
    });
    return acc
        .map((k, l) => MapEntry(k, l.reduce((a, b) => a + b) / l.length));
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Histórico',
      onRefresh: _autoRefresh,
      autoRefresh: const Duration(seconds: 20),
      children: [
        if (_loadingDevices)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_devices.isEmpty)
          const Text('Nenhum dispositivo cadastrado.',
              style: TextStyle(color: AppColors.textoFraco))
        else ...[
          _buildFilters(),
          const SizedBox(height: 18),
          _buildChartCard(),
          const SizedBox(height: 14),
          _buildDownloadButton(),
        ],
      ],
    );
  }

  // ── Filtros ──
  Widget _buildFilters() {
    final lines = _availableLines;
    // valor seguro da linha selecionada
    String safeLineSel = _lineSel;
    if (_lineSel.startsWith('L')) {
      final n = int.tryParse(_lineSel.substring(1));
      if (n == null || !lines.contains(n)) safeLineSel = 'media';
    }
    final safeDeviceId = _devices.any((d) =>
            (d['device_code'] ?? d['id'].toString()) == _selectedDeviceId)
        ? _selectedDeviceId
        : null;
    final multiDevices = _devices.length > 1;

    return HoverCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Dispositivo: só aparece quando há mais de um módulo
              if (multiDevices)
                _labeledDropdown<String?>(
                  'Dispositivo',
                  safeDeviceId,
                  _devices.map((d) {
                    final id =
                        (d['device_code'] as String?) ?? d['id'].toString();
                    final tipo = (d['type'] ?? 'campo') == 'estufa' ? '🏠' : '🌱';
                    return DropdownMenuItem<String?>(
                        value: id, child: Text('$tipo ${d['name'] ?? id}'));
                  }).toList(),
                  (v) {
                    setState(() {
                      _selectedDeviceId = v;
                      _lineSel = 'media';
                      _historico = [];
                    });
                    _fetchHistory();
                  },
                ),
              _labeledDropdown<String>(
                'Sensor',
                _sensorType,
                const [
                  DropdownMenuItem(
                      value: 'umidade_media', child: Text('Média por linha')),
                  DropdownMenuItem(value: 'umidade', child: Text('Sensores')),
                ],
                (v) => setState(() => _sensorType = v ?? 'umidade_media'),
              ),
              _labeledDropdown<String>(
                'Visualização',
                safeLineSel,
                [
                  const DropdownMenuItem(
                      value: 'media', child: Text('Média do campo')),
                  const DropdownMenuItem(
                      value: 'todas', child: Text('Todas as linhas')),
                  ...lines.map((l) => DropdownMenuItem(
                      value: 'L$l', child: Text('Linha $l'))),
                ],
                (v) => setState(() => _lineSel = v ?? 'media'),
              ),
              _labeledDropdown<String>(
                'Agrupar por',
                _groupBy,
                const [
                  DropdownMenuItem(value: 'auto', child: Text('Automático')),
                  DropdownMenuItem(value: 'hora', child: Text('Por hora')),
                  DropdownMenuItem(value: 'dia', child: Text('Por dia')),
                  DropdownMenuItem(value: 'semana', child: Text('Por semana')),
                ],
                (v) => setState(() => _groupBy = v ?? 'auto'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _presetChip('1h', '1 hora'),
            _presetChip('6h', '6 horas'),
            _presetChip('24h', '24 horas'),
            _presetChip('7d', '7 dias'),
            ActionChip(
              avatar: const Icon(Icons.tune, size: 16),
              label: Text(_preset == 'custom' ? _customLabel() : 'Personalizado'),
              backgroundColor: _preset == 'custom'
                  ? AppColors.laranja.withOpacity(0.15)
                  : AppColors.superficie2,
              side: BorderSide(
                  color: _preset == 'custom' ? AppColors.laranja : AppColors.borda),
              onPressed: _pickCustom,
            ),
          ]),
        ],
      ),
    );
  }

  String _customLabel() {
    if (_start == null || _end == null) return 'Personalizado';
    final s = _start!.toLocal();
    final e = _end!.toLocal();
    String f(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return '${f(s)} → ${f(e)}';
  }

  Future<void> _pickCustom() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (range == null) return;
    final startTime = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 0, minute: 0),
        helpText: 'Hora inicial');
    final endTime = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 23, minute: 59),
        helpText: 'Hora final');
    final st = startTime ?? const TimeOfDay(hour: 0, minute: 0);
    final et = endTime ?? const TimeOfDay(hour: 23, minute: 59);
    setState(() {
      _preset = 'custom';
      _start = DateTime(range.start.year, range.start.month, range.start.day,
              st.hour, st.minute)
          .toUtc();
      _end = DateTime(range.end.year, range.end.month, range.end.day, et.hour,
              et.minute)
          .toUtc();
    });
    _fetchHistory();
  }

  Widget _presetChip(String value, String label) {
    final sel = _preset == value;
    return ChoiceChip(
      label: Text(label),
      selected: sel,
      selectedColor: AppColors.laranja,
      labelStyle: TextStyle(
          color: sel ? Colors.white : AppColors.texto,
          fontWeight: sel ? FontWeight.w600 : FontWeight.normal),
      backgroundColor: AppColors.superficie2,
      onSelected: (_) {
        setState(() => _preset = value);
        _computeRange();
        _fetchHistory();
      },
    );
  }

  Widget _labeledDropdown<T>(String label, T value,
      List<DropdownMenuItem<T>> items, ValueChanged<T?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 11, color: AppColors.textoFraco)),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.superficie2,
            borderRadius: BorderRadius.circular(AppRadii.sm),
            border: Border.all(color: AppColors.borda),
          ),
          child: DropdownButton<T>(
            value: value,
            underline: const SizedBox(),
            items: items,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  // ── Gráfico ──
  Widget _buildChartCard() {
    final display = _displaySeries();

    final tsSet = <String>{};
    for (final s in display) {
      tsSet.addAll(s.$2.keys);
    }
    final allTs = tsSet.toList()..sort();
    final tsIndex = {for (int i = 0; i < allTs.length; i++) allTs[i]: i};

    const unit = '%';
    final single = display.length == 1;

    Widget chartBody;
    if (_loadingHistory) {
      chartBody = const SizedBox(
          height: 250, child: Center(child: CircularProgressIndicator()));
    } else if (display.isEmpty || allTs.isEmpty) {
      chartBody = SizedBox(
        height: 250,
        child: Center(
          child: Text(
            _historico.isEmpty
                ? 'Nenhum dado no período.\nLigue o simulador ou amplie o período.'
                : 'Sem dados para esta seleção.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textoFraco),
          ),
        ),
      );
    } else {
      double minY = 1e9, maxY = -1e9;
      for (final s in display) {
        for (final v in s.$2.values) {
          if (v < minY) minY = v;
          if (v > maxY) maxY = v;
        }
      }
      final pad = ((maxY - minY) * 0.15).clamp(2.0, 50.0);
      final loY = minY - pad, hiY = maxY + pad;

      final bars = <LineChartBarData>[];
      for (int i = 0; i < display.length; i++) {
        final entries = display[i].$2.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key));
        final spots = [
          for (final e in entries) FlSpot(tsIndex[e.key]!.toDouble(), e.value)
        ];
        bars.add(LineChartBarData(
          spots: spots,
          isCurved: true,
          curveSmoothness: 0.3,
          barWidth: 3,
          gradient: single
              ? _humidityGradient(loY, hiY)
              : LinearGradient(colors: [
                  _lineColors[i % _lineColors.length],
                  _lineColors[i % _lineColors.length],
                ]),
          dotData: FlDotData(show: spots.length <= 25),
          belowBarData: BarAreaData(
            show: single,
            gradient: single
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.verdeAgua.withOpacity(0.25),
                      AppColors.verdeAgua.withOpacity(0.0),
                    ],
                  )
                : null,
          ),
        ));
      }

      chartBody = SizedBox(
        height: 250,
        child: LineChart(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          LineChartData(
            minY: loY,
            maxY: hiY,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (v) =>
                  FlLine(color: AppColors.borda.withOpacity(0.7), strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 42,
                  getTitlesWidget: (v, m) => Text('${v.toStringAsFixed(0)}$unit',
                      style: const TextStyle(
                          fontSize: 10, color: AppColors.textoFraco)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: (allTs.length / 4).ceilToDouble().clamp(1, 99999),
                  getTitlesWidget: (v, m) {
                    final idx = v.toInt();
                    if (idx < 0 || idx >= allTs.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(_axisLabel(allTs[idx]),
                          style: const TextStyle(
                              fontSize: 9, color: AppColors.textoFraco)),
                    );
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => AppColors.verdeEscuro,
                getTooltipItems: (touched) => touched
                    .map((s) => LineTooltipItem('${s.y.toStringAsFixed(1)}$unit',
                        const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w600)))
                    .toList(),
              ),
            ),
            lineBarsData: bars,
          ),
        ),
      );
    }

    final dev = _selectedDevice;
    final modeLabel = _lineSel == 'media'
        ? 'Média do campo'
        : (_lineSel == 'todas' ? 'Todas as linhas' : 'Linha ${_lineSel.substring(1)}');
    const groupNames = {
      'hora': 'por hora',
      'dia': 'por dia',
      'semana': 'por semana',
      'bruto': ''
    };
    final groupLabel = groupNames[_effectiveGroup()] ?? '';
    final titulo = dev == null
        ? 'Gráfico'
        : '${dev['name'] ?? _selectedDeviceId} · $modeLabel'
            '${groupLabel.isNotEmpty ? ' · $groupLabel' : ''}';

    return RepaintBoundary(
      key: _chartKey,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.borda),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    gradient: AppColors.gradAgua,
                    borderRadius: BorderRadius.circular(AppRadii.sm)),
                child:
                    const Icon(Icons.show_chart, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(titulo,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.marrom)),
              ),
            ]),
            const SizedBox(height: 18),
            chartBody,
            if (!single && display.isNotEmpty) ...[
              const SizedBox(height: 12),
              _legend([for (final s in display) s.$1]),
            ],
            if (single && display.isNotEmpty) ...[
              const SizedBox(height: 12),
              _humidityLegend(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _legend(List<String> labels) {
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        for (int i = 0; i < labels.length; i++)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 12,
                height: 4,
                decoration: BoxDecoration(
                    color: _lineColors[i % _lineColors.length],
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 6),
            Text(labels[i],
                style:
                    const TextStyle(fontSize: 12, color: AppColors.textoFraco)),
          ]),
      ],
    );
  }

  Widget _humidityLegend() {
    Widget item(Color c, String t) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(t,
              style: const TextStyle(fontSize: 11, color: AppColors.textoFraco)),
        ]);
    return Wrap(spacing: 14, runSpacing: 6, children: [
      const Text('Cor pela umidade:',
          style: TextStyle(fontSize: 11, color: AppColors.textoFraco)),
      item(const Color(0xFFD0432E), 'Seco (<30%)'),
      item(AppColors.laranja, 'Baixo'),
      item(AppColors.verdeClaro, 'Ideal'),
      item(AppColors.verdeAgua, 'Úmido (>80%)'),
    ]);
  }

  /// Gradiente vertical: a cor varia conforme o nível de umidade (eixo Y).
  LinearGradient _humidityGradient(double minY, double maxY) {
    final span = (maxY - minY).abs() < 1 ? 1.0 : (maxY - minY);
    double p(double h) => ((h - minY) / span).clamp(0.0, 1.0);
    final anchors = <MapEntry<double, Color>>[
      const MapEntry(0, Color(0xFFD0432E)),
      const MapEntry(30, AppColors.laranja),
      const MapEntry(55, AppColors.verdeClaro),
      const MapEntry(80, AppColors.verdeAgua),
      const MapEntry(100, AppColors.verdeEscuro),
    ];
    final stops = <double>[];
    final colors = <Color>[];
    for (final a in anchors) {
      final s = p(a.key);
      if (stops.isEmpty || s > stops.last) {
        stops.add(s);
        colors.add(a.value);
      } else {
        colors[colors.length - 1] = a.value;
      }
    }
    if (stops.length == 1) {
      return LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [colors.first, colors.first]);
    }
    if (stops.first > 0) {
      stops.insert(0, 0);
      colors.insert(0, colors.first);
    }
    if (stops.last < 1) {
      stops.add(1);
      colors.add(colors.last);
    }
    return LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        stops: stops,
        colors: colors);
  }

  String _axisLabel(String key) {
    final g = _effectiveGroup();
    String two(int n) => n.toString().padLeft(2, '0');
    try {
      if (g == 'hora') {
        final p = key.split('T');
        final d = DateTime.parse(p[0]);
        return '${two(d.day)}/${two(d.month)} ${p[1]}h';
      }
      if (g == 'dia' || g == 'semana') {
        final d = DateTime.parse(key);
        return '${two(d.day)}/${two(d.month)}';
      }
      // bruto
      final dt = DateTime.parse(key).toLocal();
      final spanHours = (_start != null && _end != null)
          ? _end!.difference(_start!).inHours
          : 24;
      return spanHours <= 48
          ? '${two(dt.hour)}:${two(dt.minute)}'
          : '${two(dt.day)}/${two(dt.month)}';
    } catch (_) {
      return '';
    }
  }

  // ── Download ──
  Widget _buildDownloadButton() {
    return ElevatedButton.icon(
      onPressed: _downloading ? null : _downloadChart,
      icon: _downloading
          ? const SizedBox(
              width: 16,
              height: 16,
              child:
                  CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : const Icon(Icons.download, size: 18),
      label: const Text('Baixar gráfico (PNG)'),
    );
  }

  Future<void> _downloadChart() async {
    setState(() => _downloading = true);
    try {
      final boundary =
          _chartKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(RegExp(r'[:.]'), '-')
          .substring(0, 19);
      final name = 'ceres_${_selectedDeviceId ?? 'grafico'}_$stamp.png';
      final msg = await savePng(bytes, name);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(msg ?? 'Não foi possível baixar nesta plataforma.')));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao gerar imagem: $e')));
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }
}
