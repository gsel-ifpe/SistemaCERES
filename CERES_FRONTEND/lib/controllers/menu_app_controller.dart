import 'package:flutter/material.dart';

enum UserRole { user, admin, tech }

class MenuAppController extends ChangeNotifier {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  GlobalKey<ScaffoldState> get scaffoldKey => _scaffoldKey;

  int _selectedIndex = 0;
  int get selectedIndex => _selectedIndex;

  // 🔹 Role do usuário logado — vem do backend no login
  UserRole _role = UserRole.user;
  UserRole get role => _role;
  bool get isAdmin => _role == UserRole.admin;
  bool get isTech => _role == UserRole.tech;

  /// Índice da tela de Perfil conforme o conjunto de telas de cada papel.
  int get profileIndex {
    switch (_role) {
      case UserRole.admin:
        return 3;
      case UserRole.tech:
        return 2;
      case UserRole.user:
        return 4;
    }
  }

  /// Só o usuário comum tem a tela de Configurações.
  bool get hasSettings => _role == UserRole.user;
  int get settingsIndex => 5;

  void changePage(int index) {
    _selectedIndex = index;
    notifyListeners();
  }

  void setRole(UserRole role) {
    _role = role;
    _selectedIndex = 0;
    notifyListeners();
  }

  void controlMenu() {
    final state = scaffoldKey.currentState;
    if (state == null) return;
    if (state.hasDrawer) state.openDrawer();
  }
}
