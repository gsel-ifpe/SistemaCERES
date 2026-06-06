// lib/screens/dashboard/components/recent_files.dart
//
// ⚠️  REMOVIDO — A seção "Alertas Recentes" foi desativada.
// Os dados demo foram removidos. Esta tela será reimplementada
// quando o backend tiver suporte a alertas reais (ex: endpoint /api/alerts).
//
// Para reativar: criar endpoint no backend, atualizar ApiService,
// e substituir este arquivo pelo widget com DataTable conectado.

import 'package:flutter/material.dart';

/// Placeholder vazio — não renderiza nada.
/// Mantido para não quebrar imports existentes.
class RecentFiles extends StatelessWidget {
  const RecentFiles({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
