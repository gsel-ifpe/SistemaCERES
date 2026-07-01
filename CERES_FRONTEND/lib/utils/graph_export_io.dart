// Implementação para mobile/desktop: salva em arquivo temporário.
import 'dart:io';
import 'dart:typed_data';

Future<String?> savePng(Uint8List bytes, String filename) async {
  try {
    final file = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}$filename');
    await file.writeAsBytes(bytes);
    return 'Salvo em: ${file.path}';
  } catch (_) {
    return null;
  }
}

Future<String?> saveText(String content, String filename) async {
  try {
    final file = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}$filename');
    await file.writeAsString(content);
    return 'Salvo em: ${file.path}';
  } catch (_) {
    return null;
  }
}
