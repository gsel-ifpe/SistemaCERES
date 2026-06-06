import 'package:flutter/foundation.dart';

/// Preferências de notificação compartilhadas entre Configurações e Dashboard.
/// Mantidas em memória na sessão (persistência em backend/local pode ser
/// adicionada depois). `configured` indica se o usuário já revisou os alertas.
class NotificationPrefs extends ChangeNotifier {
  NotificationPrefs._();
  static final NotificationPrefs instance = NotificationPrefs._();

  bool _enabled = false;
  bool _deviceOffline = true;
  bool _valveOpen = false;
  bool _configured = false;

  bool get enabled => _enabled;
  bool get deviceOffline => _deviceOffline;
  bool get valveOpen => _valveOpen;
  bool get configured => _configured;

  void setEnabled(bool v) {
    _enabled = v;
    _configured = true;
    notifyListeners();
  }

  void setDeviceOffline(bool v) {
    _deviceOffline = v;
    _configured = true;
    notifyListeners();
  }

  void setValveOpen(bool v) {
    _valveOpen = v;
    _configured = true;
    notifyListeners();
  }
}
