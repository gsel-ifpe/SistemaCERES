// Implementação web: dispara o download no navegador.
import 'dart:html' as html;
import 'dart:typed_data';

Future<String?> savePng(Uint8List bytes, String filename) =>
    _download(html.Blob([bytes], 'image/png'), filename);

Future<String?> saveText(String content, String filename) =>
    _download(html.Blob([content], 'text/csv'), filename);

Future<String?> _download(html.Blob blob, String filename) async {
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)..download = filename;
  html.document.body!.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
  return 'Download iniciado: $filename';
}
