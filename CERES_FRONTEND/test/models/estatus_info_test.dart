// Testes do mapeamento de dispositivo vindo do backend.
import 'package:flutter_test/flutter_test.dart';
import 'package:ceres/models/my_files.dart';

void main() {
  group('EstatusInfo.fromDevice', () {
    test('marca online quando o backend envia online: true', () {
      final info = EstatusInfo.fromDevice({
        'name': 'Campo Norte',
        'device_code': 'Ceres_Atlas',
        'online': true,
        'status': 'online',
      });
      expect(info.online, isTrue);
      expect(info.title, 'Campo Norte');
      expect(info.info, 'Ceres_Atlas');
    });

    test('marca offline quando status é inativo', () {
      final info = EstatusInfo.fromDevice({
        'name': 'Estufa 1',
        'device_code': 'EST001',
        'online': false,
        'status': 'inativo',
      });
      expect(info.online, isFalse);
    });

    test('aceita status legado "ativo" como online', () {
      final info = EstatusInfo.fromDevice({'device_code': 'X1', 'status': 'ativo'});
      expect(info.online, isTrue);
    });

    test('status legado "online" ainda é aceito (compatibilidade)', () {
      // O backend atual sempre envia status e online coerentes (status é
      // derivado de last_seen), então este caso só ocorre com dados legados.
      final info = EstatusInfo.fromDevice({
        'device_code': 'X1',
        'status': 'online',
        'online': false,
      });
      expect(info.online, isTrue);
    });

    test('usa device_code como título quando não há nome', () {
      final info = EstatusInfo.fromDevice({'device_code': 'SEM_NOME'});
      expect(info.title, 'SEM_NOME');
      expect(info.online, isFalse);
    });

    test('cai para "Módulo" quando não há nome nem código', () {
      final info = EstatusInfo.fromDevice({});
      expect(info.title, 'Módulo');
      expect(info.info, '');
      expect(info.location, isNull);
    });

    test('preserva a localização quando informada', () {
      final info = EstatusInfo.fromDevice({
        'device_code': 'A1',
        'location': 'Talhão 3',
      });
      expect(info.location, 'Talhão 3');
    });
  });
}
