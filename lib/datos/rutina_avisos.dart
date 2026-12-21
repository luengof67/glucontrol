// Rutina de avisos: lógica pura (sin notificaciones ni Firebase) para
// poder probarla. La idea: el aviso solo suena si falta la medida o la
// toma de ese momento; si ya está apuntada, no molesta.

import 'datos.dart' show fechaTexto;
import 'modelos.dart';

/// Momentos de medición con hora de partida para crear la rutina de una
/// vez. Son solo un punto de partida: cada aviso se edita después con la
/// hora y los días de Jose.
const rutinaMedicion = <(String, String)>[
  ('ayunas', '08:00'),
  ('antes_desayuno', '08:30'),
  ('despues_desayuno', '10:30'),
  ('antes_comida', '14:00'),
  ('despues_comida', '16:00'),
  ('antes_cena', '21:00'),
  ('despues_cena', '23:00'),
  ('antes_dormir', '23:30'),
];

/// ¿Ya hay una medida de ese momento ese día?
bool medidaHecha(List<Lectura> lecturas, String momento, String fecha) =>
    momento.isNotEmpty &&
    lecturas.any((l) => l.fecha == fecha && l.momento == momento);

/// ¿Ya está apuntada la toma de ese horario ese día?
///
/// Igual que la fila de tomas de hoy: una toma sin horario asignado cubre
/// el primer horario que falte, en orden.
bool tomaHecha(List<Toma> tomas, Medicamento m, String horario, String fecha) {
  final hechas =
      tomas.where((t) => t.medId == m.id && t.fecha == fecha).toList();
  if (hechas.any((t) => t.horario == horario)) return true;
  final libres = hechas.where((t) => t.horario.isEmpty).length;
  var faltanAntes = 0;
  for (final h in m.horarios) {
    if (h == horario) break;
    if (!hechas.any((t) => t.horario == h)) faltanAntes++;
  }
  return libres > faltanAntes;
}

/// Próximas fechas de un aviso dentro de la ventana de [diasVentana] días.
///
/// - Solo fechas futuras (después de [ahora]).
/// - [dias] en formato JS: 0 = domingo ... 6 = sábado.
/// - Si [hechoEn] dice que ese día ya está hecho, esa fecha se salta:
///   así, al apuntar la medida o la toma, el aviso de hoy desaparece al
///   reprogramar.
List<DateTime> proximasFechasAviso(
  DateTime ahora,
  String hora,
  List<int> dias, {
  bool Function(String fecha)? hechoEn,
  int diasVentana = 7,
}) {
  final p = hora.split(':');
  final h = p.isNotEmpty ? int.tryParse(p[0]) ?? 9 : 9;
  final mi = p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0;
  final fechas = <DateTime>[];
  for (var k = 0; k < diasVentana; k++) {
    final dia = DateTime(ahora.year, ahora.month, ahora.day + k, h, mi);
    if (!dia.isAfter(ahora)) continue;
    if (!dias.contains(dia.weekday % 7)) continue;
    if (hechoEn != null && hechoEn(fechaTexto(dia))) continue;
    fechas.add(dia);
  }
  return fechas;
}
