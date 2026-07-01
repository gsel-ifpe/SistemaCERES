// lib/screens/dashboard/dashboard_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:teagfafdf/services/api_service.dart';
import 'package:teagfafdf/services/notification_prefs.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/app_page.dart';
import 'package:teagfafdf/widgets/ui.dart';
import 'package:teagfafdf/models/my_files.dart';
import 'components/file_info_card.dart';
import 'components/dashboard_alerts.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Map<String, dynamic>> _devices = [];
  bool _loading = true;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    NotificationPrefs.instance.load();
    _timer = Timer.periodic(
        const Duration(seconds: 15), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final data = await ApiService.getDevices();
      if (!mounted) return;
      setState(() {
        _devices = data.cast<Map<String, dynamic>>();
        _error = null;
      });
    } catch (_) {
      if (mounted && !silent) {
        setState(() => _error = 'Não foi possível carregar os módulos.');
      }
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  int _columns(double w) {
    if (w < 620) return 1;
    if (w < 1040) return 2;
    if (w < 1480) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final items =
        _devices.map((d) => EstatusInfo.fromDevice(d)).toList();

    return AppPage(
      title: 'Dashboard',
      onRefresh: () => _load(silent: true),
      autoRefresh: const Duration(seconds: 15),
      children: [
        // ── Alertas ──
        DashboardAlerts(devices: _devices),
        const SizedBox(height: AppSpacing.lg),

        // ── Módulos ──
        SectionTitle('Módulos Controladores', icon: Icons.hub_outlined),
        const SizedBox(height: 16),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          _info(Icons.wifi_off, _error!, AppColors.erro)
        else if (items.isEmpty)
          _info(Icons.inbox_outlined, 'Nenhum módulo cadastrado.',
              AppColors.textoFraco)
        else
          LayoutBuilder(builder: (context, c) {
            final cols = _columns(c.maxWidth);
            return GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                mainAxisExtent: 112,
              ),
              itemBuilder: (context, index) => FadeIn(
                delay: Duration(milliseconds: 50 * index),
                child: FileInfoCard(info: items[index]),
              ),
            );
          }),
        const SizedBox(height: 8),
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
          Text(msg,
              textAlign: TextAlign.center, style: TextStyle(color: color)),
        ]),
      );
}
