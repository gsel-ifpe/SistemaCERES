// Implementação web: dispara o download do PNG no navegador.
import 'dart:html' as html;
import 'dart:typed_data';

Future<String?> savePng(Uint8List bytes, String filename) async {
  final blob = html.Blob([bytes], 'image/png');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)..download = filename;
  html.document.body!.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
  return 'Download iniciado: $filename';
}
