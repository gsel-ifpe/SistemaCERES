// lib/screens/admin/AdminDashboardScreen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:teagfafdf/services/api_service.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/app_page.dart';
import 'package:teagfafdf/widgets/ui.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  List<dynamic> _devices = [];
  bool _loading = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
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
      setState(() => _devices = data);
    } catch (_) {
      // mantém estado anterior
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _devices.length;
    final online = _devices
        .where((d) =>
            d['online'] == true ||
            d['status'] == 'ativo' ||
            d['status'] == 'online')
        .length;
    final offline = total - online;

    return AppPage(
      title: 'Painel Administrativo',
      onRefresh: () => _load(silent: true),
      autoRefresh: const Duration(seconds: 15),
      children: [
        SectionTitle('Visão Geral', icon: Icons.insights_outlined),
        const SizedBox(height: 16),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          LayoutBuilder(builder: (context, c) {
            final stacked = c.maxWidth < 720;
            final cards = [
                    _StatCard(
                        label: 'Dispositivos',
                        value: total,
                        icon: Icons.hub_outlined,
                        gradient: AppColors.gradVerde,
                        delay: 0),
                    _StatCard(
                        label: 'Online agora',
                        value: online,
                        icon: Icons.wifi,
                        gradient: AppColors.gradAgua,
                        delay: 100),
                    _StatCard(
                        label: 'Offline',
                        value: offline,
                        icon: Icons.wifi_off,
                        gradient: AppColors.gradLaranja,
                        delay: 200),
                  ];
                  if (stacked) {
                    return Column(
                      children: [
                        for (final card in cards) ...[
                          card,
                          const SizedBox(height: 14)
                        ]
                      ],
                    );
                  }
                  return Row(
                    children: [
                      for (int i = 0; i < cards.length; i++) ...[
                        Expanded(child: cards[i]),
                        if (i < cards.length - 1) const SizedBox(width: 16),
                      ]
                    ],
                  );
          }),
        const SizedBox(height: 24),
        if (!_loading && _devices.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 36),
            decoration: BoxDecoration(
              color: AppColors.superficie,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: AppColors.borda),
            ),
            child: const Column(
              children: [
                Icon(Icons.inbox_outlined,
                    color: AppColors.textoFraco, size: 32),
                SizedBox(height: 10),
                Text('Nenhum dispositivo cadastrado ainda.',
                    style: TextStyle(color: AppColors.textoFraco)),
              ],
            ),
          ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.gradient,
    required this.delay,
  });

  final String label;
  final int value;
  final IconData icon;
  final Gradient gradient;
  final int delay;

  @override
  Widget build(BuildContext context) {
    return FadeIn(
      delay: Duration(milliseconds: delay),
      child: HoverCard(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedCount(
                  value: value,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: AppColors.marrom,
                  ),
                ),
                Text(label,
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.textoFraco)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
