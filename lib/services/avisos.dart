import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../datos/datos.dart';
import '../datos/modelos.dart';
import '../datos/permisos_avisos.dart';
import '../datos/rutina_avisos.dart';

export '../datos/permisos_avisos.dart';

/// Notificaciones: recordatorios, tomas de medicación y stock.
///
/// - Los avisos comprobables (medida de un momento concreto y tomas de
///   medicación) solo suenan si falta apuntarlo: se programan uno a uno
///   para los próximos 7 días, saltando los días ya hechos, y al apuntar
///   la medida o la toma se reprograma todo y el aviso de hoy desaparece.
///   Se renuevan cada vez que se abre la app o cambian los datos.
/// - El resto (citas, otros, glucemia sin momento) se repite solo en
///   Android; en Windows también va en ventana de 7 días.
class Avisos {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _listo = false;
  static String _ultimaFirma = '';

  /// Preparación en curso, compartida: el arranque y el botón de
  /// Recordatorios esperan la misma en vez de lanzar dos a la vez sobre
  /// el mismo plugin (antes, si el arranque tardaba más de su límite,
  /// el botón lanzaba otra en paralelo).
  static Future<void>? _preparando;

  /// Último error de preparación, resumido para enseñarlo en pantalla.
  static String? _ultimoError;

  /// Icono que quedó en uso tras la preparación.
  static String _icono = iconosNotificacion.first;

  static bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get _windows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Último error al preparar las notificaciones, si lo hubo.
  static String? get ultimoError => _ultimoError;

  static NotificationDetails get _detalles => NotificationDetails(
        android: AndroidNotificationDetails(
          'recordatorios',
          'Recordatorios',
          channelDescription: 'Medicación, medir la glucosa y citas',
          importance: Importance.high,
          priority: Priority.high,
          icon: _icono,
        ),
        windows: const WindowsNotificationDetails(),
      );

  static Future<void> iniciar() {
    if (_listo) return Future.value();
    if (!_android && !_windows) return Future.value();
    return _preparando ??= _preparar().whenComplete(() => _preparando = null);
  }

  /// Preparación por pasos aislados: si un paso cae, se sabe cuál y el
  /// resto no se queda a medias en silencio. El error queda guardado
  /// para enseñarlo en Recordatorios.
  static Future<void> _preparar() async {
    try {
      await _prepararPasos();
    } catch (e) {
      // Nada de la preparación debe tumbar el arranque ni el botón.
      _listo = false;
      _ultimoError = resumirErrorPreparacion('preparar', e);
      debugPrint('Avisos: $_ultimoError');
    }
  }

  static Future<void> _prepararPasos() async {
    _prepararZonaHoraria();
    Object? ultimoFallo;
    // Primero la gota de siempre; si el móvil no resuelve ese icono,
    // se reintenta con el icono de la app en vez de quedarse sin avisos.
    for (final icono in iconosNotificacion) {
      try {
        await _inicializarPlugin(icono);
        _icono = icono;
        ultimoFallo = null;
        break;
      } catch (e) {
        ultimoFallo = e;
        debugPrint('Avisos: inicializar con $icono: $e');
      }
    }
    if (ultimoFallo != null) {
      _listo = false;
      _ultimoError = resumirErrorPreparacion('inicializar', ultimoFallo);
      return;
    }
    final canalOk = await _crearCanal();
    _listo = true;
    if (canalOk) _ultimoError = null;
  }

  static void _prepararZonaHoraria() {
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
    } catch (e) {
      // Sin zona de Madrid se sigue con la que traiga el sistema: los
      // avisos se programan igual, no se cae toda la preparación.
      debugPrint('Avisos: zona horaria: $e');
      try {
        tz.setLocalLocation(tz.UTC);
      } catch (_) {}
    }
  }

  static Future<void> _inicializarPlugin(String icono) async {
    final ok = await _p
        .initialize(
          settings: InitializationSettings(
            android: AndroidInitializationSettings(icono),
            windows: const WindowsInitializationSettings(
              appName: 'GluControl',
              appUserModelId: 'JoseLuengo.GluControl',
              guid: '5b3c2a7e-6f1d-4e8a-9c2b-7d4f1a0e9b63',
            ),
          ),
        )
        .timeout(const Duration(seconds: 10));
    // initialize puede devolver false sin lanzar: eso también es fallo.
    if (ok == false) {
      throw StateError('el plugin devolvió false con el icono $icono');
    }
  }

  /// Canal creado de forma explícita, no confiando en que nazca al
  /// primer aviso. Si falla, queda anotado pero los avisos siguen:
  /// Android crea el canal al mostrar la primera notificación.
  static Future<bool> _crearCanal() async {
    if (!_android) return true;
    try {
      await _pluginAndroid
          ?.createNotificationChannel(const AndroidNotificationChannel(
            'recordatorios',
            'Recordatorios',
            description: 'Medicación, medir la glucosa y citas',
            importance: Importance.high,
          ))
          .timeout(const Duration(seconds: 10));
      return true;
    } catch (e) {
      debugPrint('Avisos: crear canal: $e');
      _ultimoError = resumirErrorPreparacion('canal', e);
      return false;
    }
  }

  /// Si la inicialización falló o tardó más que el límite del arranque,
  /// se reintenta aquí en vez de dar los permisos por denegados.
  static Future<bool> _asegurarListo() async {
    if (!_listo) await iniciar();
    return _listo;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _pluginAndroid =>
      _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Estado real de los permisos, comprobado en el sistema.
  static Future<EstadoPermisosAvisos> estadoPermisos() async {
    if (!await _asegurarListo()) {
      return EstadoPermisosAvisos(listo: false, errorPreparacion: _ultimoError);
    }
    if (!_android) {
      return EstadoPermisosAvisos(
          listo: true, notificaciones: true, errorPreparacion: _ultimoError);
    }
    final a = _pluginAndroid;
    bool? notificaciones, alarmas;
    try {
      notificaciones = await a?.areNotificationsEnabled();
    } catch (e) {
      debugPrint('Avisos: areNotificationsEnabled: $e');
    }
    try {
      alarmas = await a?.canScheduleExactNotifications();
    } catch (e) {
      debugPrint('Avisos: canScheduleExactNotifications: $e');
    }
    return EstadoPermisosAvisos(
        listo: true,
        notificaciones: notificaciones,
        alarmasExactas: alarmas,
        errorPreparacion: _ultimoError);
  }

  /// Pide los permisos que falten y devuelve el estado real de después.
  ///
  /// Si ya están permitidos no pide nada. La respuesta de la petición no
  /// manda: se vuelve a comprobar el estado en el sistema, que es lo que
  /// se ve en Ajustes del móvil. Las alarmas exactas solo se piden si
  /// [pedirAlarmasExactas] (desde el botón, no al abrir la app, porque
  /// abre la pantalla de Ajustes).
  static Future<EstadoPermisosAvisos> pedirPermiso({bool pedirAlarmasExactas = false}) async {
    var estado = await estadoPermisos();
    if (!estado.listo || !_android) return estado;
    final a = _pluginAndroid;
    if (estado.notificaciones != true) {
      bool? respuesta;
      try {
        respuesta = await a?.requestNotificationsPermission();
      } catch (e) {
        debugPrint('Avisos: requestNotificationsPermission: $e');
      }
      final real = (await estadoPermisos()).notificaciones;
      estado = EstadoPermisosAvisos(
        listo: true,
        notificaciones: permisoConcedido(real, respuesta),
        alarmasExactas: estado.alarmasExactas,
        errorPreparacion: estado.errorPreparacion,
      );
    }
    if (pedirAlarmasExactas && estado.alarmasExactas == false) {
      try {
        await a?.requestExactAlarmsPermission();
      } catch (e) {
        debugPrint('Avisos: requestExactAlarmsPermission: $e');
      }
      estado = await estadoPermisos();
    }
    return estado;
  }

  /// Envía la notificación de prueba si hay permiso; devuelve el estado
  /// para poder decir qué falta si no se puede enviar.
  static Future<EstadoPermisosAvisos> probar() async {
    final estado = await pedirPermiso();
    if (!estado.listo || estado.notificaciones != true) return estado;
    try {
      await _p.show(
          id: 1, title: 'GluControl', body: 'Las notificaciones funcionan.', notificationDetails: _detalles);
    } catch (e) {
      _ultimoError = resumirErrorPreparacion('probar', e);
      debugPrint('Avisos: $_ultimoError');
      return EstadoPermisosAvisos(listo: false, errorPreparacion: _ultimoError);
    }
    return estado;
  }

  /// Vuelve a programar todo a partir de los recordatorios y medicamentos.
  /// Solo hace algo si ha cambiado alguno de ellos, o si una medida/toma de
  /// hoy ha pasado a estar hecha (o al revés), o si [forzar].
  static Future<void> reprogramar(Datos d, {bool forzar = false}) async {
    if (!await _asegurarListo()) return;
    final items = <_Item>[];
    for (final r in d.recordatorios.where((r) => r.activo && r.dias.isNotEmpty)) {
      final comprobable = r.tipo == 'glucemia' && r.momento.isNotEmpty;
      items.add(_Item(
        'r${r.id}',
        _titulo(r.tipo),
        comprobable ? '${r.nombre} · ${Momento.de(r.momento).nombre}' : r.nombre,
        r.hora,
        r.dias,
        hechoEn: comprobable
            ? (fecha) => medidaHecha(d.lecturas, r.momento, fecha)
            : null,
      ));
    }
    for (final m in d.medicamentos.where((m) => m.avisar)) {
      for (final h in m.horarios) {
        items.add(_Item(
          'm${m.id}$h',
          'Toca tomar ${m.nombre}',
          '${m.dosis.isNotEmpty ? '${m.dosis} · ' : ''}$h${m.stockBajo || m.agotado ? ' · quedan ${m.stock}' : ''}',
          h,
          const [0, 1, 2, 3, 4, 5, 6],
          hechoEn: (fecha) => tomaHecha(d.tomas, m, h, fecha),
        ));
      }
    }
    // La firma incluye si lo de hoy ya está hecho: al apuntar la medida o
    // la toma cambia la firma, se reprograma y el aviso de hoy se cancela.
    final firma = '${fechaTexto(DateTime.now())}|${items.map((i) => i.firma).join(';')}';
    if (!forzar && firma == _ultimaFirma) return;
    _ultimaFirma = firma;

    try {
      await _p.cancelAll();
    } catch (_) {}

    var modo = AndroidScheduleMode.inexactAllowWhileIdle;
    if (_android) {
      final a = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (await a?.canScheduleExactNotifications() ?? false) modo = AndroidScheduleMode.exactAllowWhileIdle;
    }

    final ahora = tz.TZDateTime.now(tz.local);
    for (final it in items) {
      final p = it.hora.split(':');
      final h = int.tryParse(p.first) ?? 9, mi = p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0;
      try {
        if (_android && it.hechoEn == null) {
          // No comprobable: se repite solo, como siempre.
          if (it.dias.length == 7) {
            await _p.zonedSchedule(
                id: _id(it.clave),
                title: it.titulo,
                body: it.cuerpo,
                scheduledDate: _proxima(ahora, h, mi, null),
                notificationDetails: _detalles,
                androidScheduleMode: modo,
                matchDateTimeComponents: DateTimeComponents.time);
          } else {
            for (final dia in it.dias) {
              await _p.zonedSchedule(
                  id: _id('${it.clave}#$dia'),
                  title: it.titulo,
                  body: it.cuerpo,
                  scheduledDate: _proxima(ahora, h, mi, dia == 0 ? 7 : dia),
                  notificationDetails: _detalles,
                  androidScheduleMode: modo,
                  matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime);
            }
          }
        } else {
          // Comprobable (o Windows): uno a uno, próximos 7 días, saltando
          // los días en que ya está hecho.
          final fechas = proximasFechasAviso(
            DateTime(ahora.year, ahora.month, ahora.day, ahora.hour, ahora.minute),
            it.hora,
            it.dias,
            hechoEn: it.hechoEn,
          );
          for (final f in fechas) {
            await _p.zonedSchedule(
                id: _id('${it.clave}@${fechaTexto(f)}'),
                title: it.titulo,
                body: it.cuerpo,
                scheduledDate: tz.TZDateTime(tz.local, f.year, f.month, f.day, f.hour, f.minute),
                notificationDetails: _detalles,
                androidScheduleMode: modo);
          }
        }
      } catch (e) {
        debugPrint('Avisos: no se pudo programar ${it.clave}: $e');
      }
    }
  }

  /// Una vez al día, al abrir la app: aviso si hay medicación agotada o baja.
  static Future<void> avisoStock(Datos d) async {
    if (!await _asegurarListo()) return;
    const almacen = FlutterSecureStorage();
    final hoy = hoyTexto();
    if (await almacen.read(key: 'gc_aviso_stock') == hoy) return;
    final agotados = d.medicamentos.where((m) => m.agotado).map((m) => m.nombre).toList();
    final bajos = d.medicamentos.where((m) => m.stockBajo).map((m) => '${m.nombre} (${m.stock})').toList();
    if (agotados.isEmpty && bajos.isEmpty) return;
    await almacen.write(key: 'gc_aviso_stock', value: hoy);
    await _p.show(
        id: 2,
        title: agotados.isNotEmpty ? 'Medicación agotada' : 'Queda poca medicación',
        body: [if (agotados.isNotEmpty) 'Agotado: ${agotados.join(', ')}', if (bajos.isNotEmpty) 'Bajo: ${bajos.join(', ')}']
            .join(' · '),
        notificationDetails: _detalles);
  }

  static String _titulo(String tipo) => switch (tipo) {
        'medicacion' => 'Medicación',
        'glucemia' => 'Toca medir la glucosa',
        'cita' => 'Cita médica',
        _ => 'Recordatorio',
      };

  /// Próxima fecha a esa hora (y ese día de la semana, 1=lunes...7=domingo).
  static tz.TZDateTime _proxima(tz.TZDateTime ahora, int h, int mi, int? diaSemana) {
    var t = tz.TZDateTime(tz.local, ahora.year, ahora.month, ahora.day, h, mi);
    while (!t.isAfter(ahora) || (diaSemana != null && t.weekday != diaSemana)) {
      t = tz.TZDateTime(tz.local, t.year, t.month, t.day + 1, h, mi);
    }
    return t;
  }

  /// Id numérico estable a partir de un texto (FNV-1a, 31 bits).
  static int _id(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return (h & 0x7FFFFFFF) | 0x10; // evita 1 y 2 (prueba y stock)
  }
}

class _Item {
  final String clave, titulo, cuerpo, hora;
  final List<int> dias;

  /// Si no es nulo, el aviso solo suena los días en que esto sea falso
  /// (falta la medida o la toma de ese día).
  final bool Function(String fecha)? hechoEn;
  _Item(this.clave, this.titulo, this.cuerpo, this.hora, this.dias, {this.hechoEn});
  String get firma =>
      '$clave|$titulo|$cuerpo|$hora|${dias.join(',')}|${hechoEn == null ? '-' : hechoEn!(hoyTexto())}';
}
