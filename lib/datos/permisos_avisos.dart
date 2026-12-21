/// Estado real de los permisos que necesitan los avisos.
///
/// Antes la app se fiaba solo de lo que devolvía la petición de permiso:
/// si el plugin no había terminado de inicializarse, o la respuesta venía
/// vacía, decía «Sin permiso» aunque en Ajustes del móvil estuviera todo
/// permitido. Ahora manda el estado real comprobado en el sistema.
class EstadoPermisosAvisos {
  /// El plugin de notificaciones quedó inicializado.
  final bool listo;

  /// Notificaciones permitidas; nulo si no se pudo comprobar.
  final bool? notificaciones;

  /// Alarmas exactas permitidas; nulo si no aplica (Windows) o no se
  /// pudo comprobar.
  final bool? alarmasExactas;

  const EstadoPermisosAvisos({
    required this.listo,
    this.notificaciones,
    this.alarmasExactas,
  });

  bool get todoPermitido =>
      listo && notificaciones == true && alarmasExactas != false;

  /// Qué decirle a Jose, distinguiendo qué permiso falta de verdad.
  String get mensaje {
    if (!listo) {
      return 'No se pudieron preparar las notificaciones: '
          'cierra GluControl y vuelve a abrirla';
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
