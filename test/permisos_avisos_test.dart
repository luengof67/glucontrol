import 'package:flutter_test/flutter_test.dart';
import 'package:glucontrol/datos/permisos_avisos.dart';

void main() {
  group('permisoConcedido: manda el estado real', () {
    test('permitido en Ajustes aunque la petición devuelva falso o nada', () {
      expect(permisoConcedido(true, false), isTrue);
      expect(permisoConcedido(true, null), isTrue);
    });

    test('denegado en Ajustes aunque la petición diga que sí', () {
      expect(permisoConcedido(false, true), isFalse);
    });

    test('sin estado real vale la respuesta de la petición', () {
      expect(permisoConcedido(null, true), isTrue);
      expect(permisoConcedido(null, false), isFalse);
      expect(permisoConcedido(null, null), isFalse);
    });
  });

  group('mensaje según qué falte de verdad', () {
    test('todo permitido no dice «sin permiso»', () {
      const e = EstadoPermisosAvisos(listo: true, notificaciones: true, alarmasExactas: true);
      expect(e.todoPermitido, isTrue);
      expect(e.mensaje, contains('Permisos concedidos'));
      expect(e.mensaje, isNot(contains('Sin permiso')));
    });

    test('solo faltan las alarmas exactas y lo dice', () {
      const e = EstadoPermisosAvisos(listo: true, notificaciones: true, alarmasExactas: false);
      expect(e.todoPermitido, isFalse);
      expect(e.mensaje, contains('Notificaciones permitidas'));
      expect(e.mensaje, contains('alarmas exactas'));
    });

    test('sin notificaciones señala ese permiso', () {
      const e = EstadoPermisosAvisos(listo: true, notificaciones: false, alarmasExactas: true);
      expect(e.todoPermitido, isFalse);
      expect(e.mensaje, contains('Sin permiso de notificaciones'));
    });

    test('plugin sin inicializar no se confunde con permiso denegado', () {
      const e = EstadoPermisosAvisos(listo: false);
      expect(e.todoPermitido, isFalse);
      expect(e.mensaje, contains('vuelve a abrirla'));
      expect(e.mensaje, isNot(contains('Sin permiso')));
    });

    test('Windows: sin alarmas exactas que pedir, concedido', () {
      const e = EstadoPermisosAvisos(listo: true, notificaciones: true);
      expect(e.todoPermitido, isTrue);
      expect(e.mensaje, contains('concedido'));
    });
  });
}
