/// Estado real de los permisos que necesitan los avisos.
///
/// Antes la app se fiaba solo de lo que devolvía la petición de permiso:
/// si el plugin no había terminado de inicializarse, o la respuesta venía
/// vacía, decía «Sin permiso» aunque en Ajustes del móvil estuviera todo
/// permitido. Ahora manda el estado real comprobado en el sistema.
///
/// Y si la preparación de las notificaciones falla, el error se guarda y
/// se enseña (paso + detalle corto): sin eso, en el móvil de Jose solo se
/// veía un genérico «cierra y vuelve a abrirla» y no había forma de saber
/// qué paso había caído.
class EstadoPermisosAvisos {
  /// El plugin de notificaciones quedó inicializado.
  final bool listo;

  /// Notificaciones permitidas; nulo si no se pudo comprobar.
  final bool? notificaciones;

  /// Alarmas exactas permitidas; nulo si no aplica (Windows) o no se
  /// pudo comprobar.
  final bool? alarmasExactas;

  /// Último error al preparar las notificaciones, ya resumido para
  /// enseñarlo en pantalla. Nulo si la preparación fue bien.
  final String? errorPreparacion;

  const EstadoPermisosAvisos({
    required this.listo,
    this.notificaciones,
    this.alarmasExactas,
    this.errorPreparacion,
  });

  bool get todoPermitido =>
      listo && notificaciones == true && alarmasExactas != false;

  /// Qué decirle a Jose, distinguiendo qué permiso falta de verdad.
  String get mensaje {
    if (!listo) {
      final detalle = errorPreparacion;
      if (detalle != null && detalle.isNotEmpty) {
        return 'No se pudieron preparar las notificaciones ($detalle). '
            'Toca «Permitir notificaciones» para reintentarlo; '
            'si sigue igual, manda una captura de este mensaje';
      }
      return 'No se pudieron preparar las notificaciones: '
          'toca «Permitir notificaciones» para reintentarlo';
    }
    if (notificaciones != true) {
      return 'Sin permiso de notificaciones: actívalo en Ajustes → '
          'Aplicaciones → GluControl → Notificaciones';
    }
    if (alarmasExactas == false) {
      return 'Notificaciones permitidas, pero faltan las alarmas exactas: '
          'Ajustes → Aplicaciones → GluControl → Alarmas y recordatorios';
    }
    if (alarmasExactas == true) {
      return 'Permisos concedidos: notificaciones y alarmas exactas';
    }
    return 'Permiso de notificaciones concedido';
  }
}

/// Qué vale tras pedir un permiso: manda el estado real comprobado
/// después; la respuesta de la petición solo sirve si no se pudo
/// comprobar el estado.
bool permisoConcedido(bool? estadoReal, bool? respuestaPeticion) =>
    estadoReal ?? respuestaPeticion ?? false;

/// Iconos de notificación a probar, en orden: primero la gota de siempre
/// y, si el móvil no la resuelve, el icono de la app. Antes un icono que
/// no se encontraba tumbaba toda la preparación y no había avisos.
///
/// Ojo: como solo se nombran aquí como texto, el optimizador de recursos
/// de la compilación release los daba por no usados y los borraba del
/// APK (en el móvil: «The resource ic_launcher could not be found»,
/// aunque los PNG estuvieran en el proyecto). Se conservan gracias a
/// android/app/src/main/res/raw/keep.xml; si se cambia un nombre aquí,
/// hay que cambiarlo también allí.
const iconosNotificacion = ['ic_stat_gota', 'ic_launcher'];

/// Siguiente icono a probar tras fallar [actual], o nulo si ya no quedan.
String? siguienteIconoNotificacion(String actual) {
  final i = iconosNotificacion.indexOf(actual);
  if (i < 0 || i + 1 >= iconosNotificacion.length) return null;
  return iconosNotificacion[i + 1];
}

/// Resume un error de preparación para enseñarlo en pantalla: paso que
/// falló y detalle en una línea, sin trazas ni textos enormes. Así una
/// captura de Jose dice exactamente qué cayó.
String resumirErrorPreparacion(String paso, Object? error) {
  var detalle = '${error ?? 'sin detalle'}'
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  // Las excepciones de plataforma traen prefijos largos; fuera.
  detalle = detalle
      .replaceFirst(RegExp(r'^PlatformException\([^,]*,\s*'), '')
      .replaceFirst(RegExp(r'^Exception:\s*'), '');
  if (detalle.endsWith(')')) detalle = detalle.substring(0, detalle.length - 1);
  if (detalle.length > 140) detalle = '${detalle.substring(0, 137)}…';
  if (detalle.isEmpty) detalle = 'sin detalle';
  return '$paso: $detalle';
}
