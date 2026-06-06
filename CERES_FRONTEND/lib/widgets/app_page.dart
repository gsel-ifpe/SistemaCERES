import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:teagfafdf/responsive.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/screens/dashboard/components/header.dart';

/// Casca padrão das telas do CERES 2.0.
///
/// • Mobile: header SEMPRE fixo no topo.
/// • Desktop/tela grande: header esconde ao rolar para baixo e reaparece ao
///   rolar para cima (estilo YouTube).
/// • [onRefresh] + [autoRefresh] cuidam da atualização automática (sem botão).
class AppPage extends StatefulWidget {
  const AppPage({
    super.key,
    this.title,
    required this.children,
    this.onRefresh,
    this.autoRefresh,
    this.maxWidth = 1400,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  final String? title;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final Duration? autoRefresh;
  final double maxWidth;
  final EdgeInsets padding;

  @override
  State<AppPage> createState() => _AppPageState();
}

class _AppPageState extends State<AppPage> {
  final ScrollController _sc = ScrollController();
  Timer? _timer;
  bool _headerVisible = true;
  static const double _headerSpace = 92;

  @override
  void initState() {
    super.initState();
    _sc.addListener(_onScroll);
    if (widget.autoRefresh != null && widget.onRefresh != null) {
      _timer = Timer.periodic(widget.autoRefresh!, (_) async {
        if (mounted) await widget.onRefresh!.call();
      });
    }
  }

  void _onScroll() {
    if (!_sc.hasClients) return;
    final dir = _sc.position.userScrollDirection;
    if (dir == ScrollDirection.reverse && _sc.offset > 80 && _headerVisible) {
      setState(() => _headerVisible = false);
    } else if (dir == ScrollDirection.forward && !_headerVisible) {
      setState(() => _headerVisible = true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sc.removeListener(_onScroll);
    _sc.dispose();
    super.dispose();
  }

  Widget _content(EdgeInsets pad) => SingleChildScrollView(
        controller: _sc,
        padding: pad,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: widget.maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: widget.children,
            ),
          ),
        ),
      );

  Widget _header() => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.maxWidth),
          child: Header(title: widget.title),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);

    // ── Mobile: header fixo no topo ──
    if (!isDesktop) {
      return Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
              child: _header(),
            ),
          ),
          Expanded(child: _content(widget.padding)),
        ],
      );
    }

    // ── Desktop: header que esconde/reaparece com a rolagem ──
    final topPad = widget.padding.copyWith(top: _headerSpace);
    return SafeArea(
      child: Stack(
        children: [
          Positioned.fill(child: _content(topPad)),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            top: _headerVisible ? 0 : -_headerSpace,
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: _headerVisible ? 1 : 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.fundo,
                  boxShadow: _sc.hasClients && _sc.offset > 10
                      ? [
                          BoxShadow(
                            color: AppColors.marrom.withOpacity(0.06),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: _header(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
