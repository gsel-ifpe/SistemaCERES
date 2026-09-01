// lib/services/api_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String _base = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080/api',
  );

  static String? _token;
  static Map<String, dynamic>? _currentUser;

  /// Base do Socket.IO (sem o sufixo /api) — ex.: http://localhost:8080
  static String get socketBase =>
      _base.endsWith('/api') ? _base.substring(0, _base.length - 4) : _base;

  // ── Token ─────────────────────────────────────────────
  static void setToken(String token) => _token = token;
  static String? get token => _token;
  static void clearToken() {
    _token = null;
    _currentUser = null;
  }

  static Map<String, dynamic>? get currentUser => _currentUser;

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  // ── AUTH ──────────────────────────────────────────────

  static Future<Map<String, dynamic>> login(
      String email, String password) async {
    final res = await http
        .post(
          Uri.parse('$_base/auth/login'),
          headers: _headers,
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(const Duration(seconds: 10));
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode == 200) {
      setToken(data['token'] as String);
      _currentUser = data['user'] as Map<String, dynamic>;
      return data;
    }
    throw Exception(data['error'] ?? 'Erro no login');
  }

  static Future<void> changePassword(
      String current, String newPwd) async {
    final res = await http.put(
      Uri.parse('$_base/auth/change-password'),
      headers: _headers,
      body: jsonEncode(
          {'currentPassword': current, 'newPassword': newPwd}),
    );
    if (res.statusCode != 200) {
      final data = jsonDecode(res.body);
      throw Exception(data['error'] ?? 'Erro ao alterar senha');
    }
  }

  // ── PERFIL ────────────────────────────────────────────

  static Future<Map<String, dynamic>> getMe() async {
    final res = await http.get(
        Uri.parse('$_base/users/me'), headers: _headers);
    if (res.statusCode == 200) {
      final data =
          jsonDecode(res.body) as Map<String, dynamic>;
      _currentUser = data;
      return data;
    }
    throw Exception('Erro ao buscar perfil');
  }

  static Future<Map<String, dynamic>> getSettings() async {
    final res = await http.get(
        Uri.parse('$_base/users/me/settings'), headers: _headers);
    if (res.statusCode == 200) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    throw Exception('Erro ao buscar preferências');
  }

  static Future<void> updateSettings({
    bool? notificationsEnabled,
    bool? deviceOffline,
    bool? valveOpen,
  }) async {
    await http.put(
      Uri.parse('$_base/users/me/settings'),
      headers: _headers,
      body: jsonEncode({
        if (notificationsEnabled != null)
          'notifications_enabled': notificationsEnabled,
        if (deviceOffline != null) 'device_offline': deviceOffline,
        if (valveOpen != null) 'valve_open': valveOpen,
      }),
    );
  }

  static Future<Map<String, dynamic>> updateMe(String name) async {
    final res = await http.put(
      Uri.parse('$_base/users/me'),
      headers: _headers,
      body: jsonEncode({'name': name}),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode == 200) {
      _currentUser = data;
      return data;
    }
    throw Exception(data['error'] ?? 'Erro ao atualizar perfil');
  }

  // ── DEVICES ───────────────────────────────────────────

  static Future<List<dynamic>> getDevices() async {
    final res = await http.get(
        Uri.parse('$_base/devices'), headers: _headers);
    if (res.statusCode == 200) return jsonDecode(res.body);
    throw Exception('Erro ao buscar dispositivos');
  }

  static Future<Map<String, dynamic>> createDevice(
      String name, String deviceCode, String location,
      {String? userId, String type = 'campo'}) async {
    final res = await http.post(
      Uri.parse('$_base/devices'),
      headers: _headers,
      body: jsonEncode({
        'name': name,
        'device_code': deviceCode,
        'location': location,
        'type': type,
        if (userId != null) 'user_id': userId,
      }),
    );
    final data = jsonDecode(res.body);
    if (res.statusCode == 201)
      return data as Map<String, dynamic>;
    throw Exception(data['error'] ?? 'Erro ao criar dispositivo');
  }

  static Future<List<dynamic>> getDiscoveredDevices() async {
    final res = await http.get(
        Uri.parse('$_base/devices/discovered'), headers: _headers);
    if (res.statusCode == 200) return jsonDecode(res.body);
    throw Exception('Erro ao detectar dispositivos');
  }

  static Future<void> assignDevice(String id, String userId) async {
    final res = await http.patch(
      Uri.parse('$_base/devices/$id/assign'),
      headers: _headers,
      body: jsonEncode({'user_id': userId}),
    );
    if (res.statusCode != 200) {
      final data = jsonDecode(res.body);
      throw Exception(data['error'] ?? 'Erro ao atribuir dispositivo');
    }
  }

  static Future<void> deleteDevice(String id) async {
    final res = await http.delete(
        Uri.parse('$_base/devices/$id'), headers: _headers);
    if (res.statusCode != 200)
      throw Exception('Erro ao desvincular dispositivo');
  }

  // ── USERS ─────────────────────────────────────────────

  static Future<List<dynamic>> getUsers() async {
    final res = await http.get(
        Uri.parse('$_base/users'), headers: _headers);
    if (res.statusCode == 200) return jsonDecode(res.body);
    throw Exception('Erro ao buscar usuários');
  }

  static Future<void> createUser({
    required String name,
    required String email,
    required String password,
    String role = 'agricultor',
  }) async {
    final res = await http.post(
      Uri.parse('$_base/users'),
      headers: _headers,
      body: jsonEncode({
        'name': name,
        'email': email,
        'password': password,
        'role': role,
      }),
    );
    if (res.statusCode != 201) {
      final data = jsonDecode(res.body);
      throw Exception(data['error'] ?? 'Erro ao criar usuário');
    }
  }

  static Future<void> deleteUser(String id) async {
    final res = await http.delete(
        Uri.parse('$_base/users/$id'), headers: _headers);
    if (res.statusCode != 200)
      throw Exception('Erro ao remover usuário');
  }

  static Future<void> resetUserPassword(
      String id, String newPassword) async {
    final res = await http.put(
      Uri.parse('$_base/users/$id/reset-password'),
      headers: _headers,
      body: jsonEncode({'newPassword': newPassword}),
    );
    if (res.statusCode != 200) {
      final data = jsonDecode(res.body);
      throw Exception(data['error'] ?? 'Erro ao resetar senha');
    }
  }

  // ── VÁLVULAS ──────────────────────────────────────────

  static Future<List<dynamic>> getValves(String deviceCode) async {
    final res = await http.get(
        Uri.parse('$_base/valves/$deviceCode'), headers: _headers);
    if (res.statusCode == 200) return jsonDecode(res.body);
    throw Exception('Erro ao buscar configuração das válvulas');
  }

  static Future<void> sendValveCommand(
      String deviceCode, int lineId, bool state) async {
    final res = await http.post(
      Uri.parse('$_base/valves/$deviceCode/command'),
      headers: _headers,
      body: jsonEncode({'line_id': lineId, 'valve_state': state}),
    );
    if (res.statusCode != 200) {
      final data = jsonDecode(res.body);
      throw Exception(data['error'] ?? 'Erro ao enviar comando');
    }
  }

  /// Configura a automação de uma linha.
  ///
  /// A faixa vai junta: o servidor recusa máximo menor ou igual ao mínimo, e
  /// mandar só um dos dois deixaria a decisão a cargo do valor já gravado.
  static Future<void> setAutomation(
      String deviceCode, int lineId,
      {bool? enabled, double? humidityMin, double? humidityMax}) async {
    final res = await http.put(
      Uri.parse('$_base/valves/$deviceCode/automation'),
      headers: _headers,
      body: jsonEncode({
        'line_id': lineId,
        if (enabled != null) 'automation_enabled': enabled,
        if (humidityMin != null) 'humidity_min': humidityMin,
        if (humidityMax != null) 'humidity_max': humidityMax,
      }),
    );
    if (res.statusCode != 200) {
      final data = jsonDecode(res.body);
      throw Exception(
          data['error'] ?? 'Erro ao salvar automação');
    }
  }

  // ── SENSORS ───────────────────────────────────────────

  static Future<List<dynamic>> getRecentSensors(
      String deviceId, {int limit = 50}) async {
    final res = await http.get(
      Uri.parse('$_base/sensors/recent/$deviceId?limit=$limit'),
      headers: _headers,
    );
    if (res.statusCode == 200) return jsonDecode(res.body);
    throw Exception('Erro ao buscar leituras');
  }

  static Future<List<dynamic>> getSensorHistory(
    String deviceId, {
    DateTime? start,
    DateTime? end,
    String? type,
  }) async {
    final params = <String, String>{
      if (start != null) 'start': start.toIso8601String(),
      if (end != null) 'end': end.toIso8601String(),
      if (type != null) 'type': type,
    };
    final uri = Uri.parse('$_base/sensors/history/$deviceId')
        .replace(
            queryParameters:
                params.isNotEmpty ? params : null);
    final res = await http.get(uri, headers: _headers);
    if (res.statusCode == 200) return jsonDecode(res.body);
    throw Exception('Erro ao buscar histórico');
  }

  // ── HEALTH ────────────────────────────────────────────

  static Future<bool> healthCheck() async {
    try {
      final res = await http
          .get(Uri.parse('$_base/health'))
          .timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}