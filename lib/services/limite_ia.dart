/// Tope diario de llamadas a la IA en este dispositivo.
///
/// La clave de Anthropic es del usuario y vive en cada dispositivo, así que
/// el contador también es local: protege de un gasto accidental sin depender
/// de ningún servidor. Se reinicia al cambiar el día.
class LimiteIA {
  static const limiteDiario = 30;

  /// Uso válido para [hoy]: si el contador guardado es de otro día, vale 0.
  static int usoDeHoy(String? fechaGuardada, int? n, String hoy) =>
      fechaGuardada == hoy ? (n ?? 0).clamp(0, limiteDiario) : 0;

  static bool puedeUsar(int usoHoy) => usoHoy < limiteDiario;

  static int restantes(int usoHoy) =>
      (limiteDiario - usoHoy).clamp(0, limiteDiario);
}
