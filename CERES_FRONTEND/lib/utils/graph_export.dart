// Seleciona a implementação conforme a plataforma (web x io).
export 'graph_export_io.dart'
    if (dart.library.html) 'graph_export_web.dart';
