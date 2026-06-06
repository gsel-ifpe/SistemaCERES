// lib/models/my_files.dart
class EstatusInfo {
  final String? title, info, location;
  final bool online;

  EstatusInfo({this.title, this.info, this.location, this.online = false});

  /// Cria um EstatusInfo a partir de um device vindo do backend
  factory EstatusInfo.fromDevice(Map<String, dynamic> device) {
    final status = device['status'] as String? ?? 'inativo';
    final isOnline =
        device['online'] == true || status == 'ativo' || status == 'online';

    return EstatusInfo(
      title: device['name'] ?? device['device_code'] ?? 'Módulo',
      info: device['device_code']?.toString() ?? '',
      location: device['location']?.toString(),
      online: isOnline,
    );
  }
}
