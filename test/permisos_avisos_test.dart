import 'dart:io';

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
      expect(e.mensaje, contains('preparar las notificaciones'));
      expect(e.mensaje, contains('reintentarlo'));
      expect(e.mensaje, isNot(contains('Sin permiso')));
    });

    test('si la preparación falló, el mensaje enseña paso y detalle', () {
      const e = EstadoPermisosAvisos(
          listo: false, errorPreparacion: 'inicializar: icono no encontrado');
      expect(e.mensaje, contains('inicializar: icono no encontrado'));
      expect(e.mensaje, contains('captura'));
      expect(e.mensaje, isNot(contains('Sin permiso')));
    });

    test('Windows: sin alarmas exactas que pedir, concedido', () {
      const e = EstadoPermisosAvisos(listo: true, notificaciones: true);
      expect(e.todoPermitido, isTrue);
      expect(e.mensaje, contains('concedido'));
    });
  });

  group('resumirErrorPreparacion', () {
    test('paso y detalle en una línea', () {
      expect(resumirErrorPreparacion('inicializar', Exception('icono\nno  encontrado')),
          'inicializar: icono no encontrado');
    });

    test('quita el prefijo largo de PlatformException', () {
      final r = resumirErrorPreparacion(
          'canal', 'PlatformException(error, no se pudo crear, null, null)');
      expect(r, startsWith('canal: no se pudo crear'));
      expect(r, isNot(contains('PlatformException')));
    });

    test('detalle enorme se recorta y sin detalle no queda vacío', () {
      expect(resumirErrorPreparacion('inicializar', 'x' * 500).length,
          lessThan(170));
      expect(resumirErrorPreparacion('canal', null), 'canal: sin detalle');
      expect(resumirErrorPreparacion('canal', ''), 'canal: sin detalle');
    });
  });

  group('icono de reserva', () {
    test('primero la gota y después el icono de la app', () {
      expect(iconosNotificacion.first, 'ic_stat_gota');
      expect(siguienteIconoNotificacion('ic_stat_gota'), 'ic_launcher');
      expect(siguienteIconoNotificacion('ic_launcher'), isNull);
      expect(siguienteIconoNotificacion('otro'), isNull);
    });

    test('cada icono existe como drawable y keep.xml lo conserva en el APK', () {
      // El plugin busca el icono por nombre en tiempo de ejecución; sin
      // keep.xml el optimizador de recursos lo borra del APK release y
      // la inicialización cae con «resource ... could not be found».
      final keep = File('android/app/src/main/res/raw/keep.xml').readAsStringSync();
      for (final icono in iconosNotificacion) {
        expect(File('android/app/src/main/res/drawable/$icono.png').existsSync(),
            isTrue,
            reason: 'falta drawable/$icono.png');
        expect(keep, contains('@drawable/$icono'),
            reason: 'keep.xml no conserva @drawable/$icono');
      }
    });
  });
}
