import 'package:flutter/foundation.dart';
import 'package:teagfafdf/services/api_service.dart';

/// Preferências de notificação, **persistidas no backend** (sobrevivem a
/// logout/troca de dispositivo). Compartilhadas entre Configurações e Dashboard.
class NotificationPrefs extends ChangeNotifier {
  NotificationPrefs._();
  static final NotificationPrefs instance = NotificationPrefs._();

  bool _enabled = false;
  bool _deviceOffline = true;
  bool _valveOpen = false;
  bool _configured = false;
  bool _loaded = false;

  bool get enabled => _enabled;
  bool get deviceOffline => _deviceOffline;
  bool get valveOpen => _valveOpen;
  bool get configured => _configured;
  bool get loaded => _loaded;

  /// Carrega do backend (idempotente — pode chamar em várias telas).
  Future<void> load() async {
    try {
      final s = await ApiService.getSettings();
      _enabled = s['notifications_enabled'] == true;
      _deviceOffline = s['device_offline'] == true;
      _valveOpen = s['valve_open'] == true;
      _configured = s['configured'] == true;
      _loaded = true;
      notifyListeners();
    } catch (_) {
      // sem conexão: mantém o que tem
    }
  }

  void _persist() {
    ApiService.updateSettings(
      notificationsEnabled: _enabled,
      deviceOffline: _deviceOffline,
      valveOpen: _valveOpen,
    );
  }

  void setEnabled(bool v) {
    _enabled = v;
    _configured = true;
    notifyListeners();
    _persist();
  }

  void setDeviceOffline(bool v) {
    _deviceOffline = v;
    _configured = true;
    notifyListeners();
    _persist();
  }

  void setValveOpen(bool v) {
    _valveOpen = v;
    _configured = true;
    notifyListeners();
    _persist();
  }
}
