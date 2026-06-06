// Implementação para mobile/desktop: salva o PNG em arquivo temporário.
import 'dart:io';
import 'dart:typed_data';

Future<String?> savePng(Uint8List bytes, String filename) async {
  try {
    final dir = Directory.systemTemp;
    final file = File('${dir.path}${Platform.pathSeparator}$filename');
    await file.writeAsBytes(bytes);
    return 'Gráfico salvo em: ${file.path}';
  } catch (_) {
    return null;
  }
}
