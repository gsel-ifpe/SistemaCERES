import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:teagfafdf/services/api_service.dart';

/// Recebe telemetria em tempo real do backend via Socket.IO.
/// Os componentes assinam [stream] e se inscrevem num device com [subscribe].
class RealtimeService {
  RealtimeService._();
  static final RealtimeService instance = RealtimeService._();

  io.Socket? _socket;
  final _controller = StreamController<Map<String, dynamic>>.broadcast();

  /// Eventos de telemetria (cada item tem device_id, read_time, lines, status).
  Stream<Map<String, dynamic>> get stream => _controller.stream;
  bool get connected => _socket?.connected ?? false;

  void _ensure() {
    if (_socket != null) return;
    _socket = io.io(
      ApiService.socketBase,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableReconnection()
          .setReconnectionDelay(2000)
          .disableAutoConnect()
          .build(),
    );
    _socket!.on('telemetry', (data) {
      try {
        _controller.add(Map<String, dynamic>.from(data as Map));
      } catch (_) {}
    });
    _socket!.connect();
  }

  void subscribe(String deviceId) {
    _ensure();
    _socket!.emit('subscribe', deviceId);
  }

  void unsubscribe(String deviceId) {
    _socket?.emit('unsubscribe', deviceId);
  }
}
