// Testes dos componentes reutilizáveis do design system.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ceres/theme/app_theme.dart';
import 'package:ceres/widgets/ui.dart';

Widget wrap(Widget child) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  testWidgets('StatusPill exibe o rótulo informado', (t) async {
    await t.pumpWidget(wrap(
      const StatusPill(label: 'Online', color: AppColors.sucesso),
    ));
    expect(find.text('Online'), findsOneWidget);
  });

  testWidgets('SectionTitle exibe o texto e o widget de ação', (t) async {
    await t.pumpWidget(wrap(
      SectionTitle('Módulos', icon: Icons.hub_outlined,
          trailing: IconButton(icon: const Icon(Icons.refresh), onPressed: () {})),
    ));
    expect(find.text('Módulos'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });

  testWidgets('AnimatedCount parte de 0 e chega ao valor final', (t) async {
    await t.pumpWidget(wrap(const AnimatedCount(value: 42)));
    // no primeiro frame ainda não chegou ao valor
    expect(find.text('42'), findsNothing);
    await t.pumpAndSettle();
    expect(find.text('42'), findsOneWidget);
  });

  testWidgets('HoverCard dispara onTap', (t) async {
    var toques = 0;
    await t.pumpWidget(wrap(
      HoverCard(onTap: () => toques++, child: const Text('cartão')),
    ));
    await t.tap(find.text('cartão'));
    expect(toques, 1);
  });

  testWidgets('FadeIn renderiza o filho após a animação', (t) async {
    await t.pumpWidget(wrap(const FadeIn(child: Text('conteúdo'))));
    await t.pumpAndSettle();
    expect(find.text('conteúdo'), findsOneWidget);
  });
}
