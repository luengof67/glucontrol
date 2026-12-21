import 'package:flutter_test/flutter_test.dart';
import 'package:glucontrol/datos/modelos.dart';
import 'package:glucontrol/datos/rutina_avisos.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('la medida hecha calla solo su momento y su día', () {
    final lecturas = [
      Lectura('1', fecha: '2026-12-22', hora: '08:05', momento: 'ayunas', valor: 119),
    ];
    expect(medidaHecha(lecturas, 'ayunas', '2026-12-22'), isTrue);
    expect(medidaHecha(lecturas, 'antes_comida', '2026-12-22'), isFalse);
    expect(medidaHecha(lecturas, 'ayunas', '2026-12-23'), isFalse);
    expect(medidaHecha(lecturas, '', '2026-12-22'), isFalse);
  });

  test('la toma apuntada calla su horario; la suelta cubre el primero que falte', () {
    final m = Medicamento('m1', nombre: 'Metformina', horarios: ['08:00', '21:00'], avisar: true);
    final conHorario = [
      Toma('t1', medId: 'm1', nombre: 'Metformina', fecha: '2026-12-22', hora: '08:02', horario: '08:00'),
    ];
    expect(tomaHecha(conHorario, m, '08:00', '2026-12-22'), isTrue);
    expect(tomaHecha(conHorario, m, '21:00', '2026-12-22'), isFalse);
    expect(tomaHecha(conHorario, m, '08:00', '2026-12-23'), isFalse);

    final suelta = [
      Toma('t2', medId: 'm1', nombre: 'Metformina', fecha: '2026-12-22', hora: '09:00'),
    ];
    expect(tomaHecha(suelta, m, '08:00', '2026-12-22'), isTrue);
    expect(tomaHecha(suelta, m, '21:00', '2026-12-22'), isFalse);
  });

  test('las próximas fechas saltan lo ya hecho, lo pasado y los días no elegidos', () {
    // Martes 2026-12-22, 07:00. Aviso a las 08:00 todos los días,
    // con la medida de hoy ya apuntada: empieza mañana.
    final ahora = DateTime(2026, 12, 22, 7);
    final fechas = proximasFechasAviso(ahora, '08:00', [0, 1, 2, 3, 4, 5, 6],
        hechoEn: (f) => f == '2026-12-22');
    expect(fechas.length, 6);
    expect(fechas.first, DateTime(2026, 12, 23, 8));

    // Hora ya pasada hoy: tampoco entra hoy.
    final pasadas = proximasFechasAviso(DateTime(2026, 12, 22, 9), '08:00', [0, 1, 2, 3, 4, 5, 6]);
    expect(pasadas.first, DateTime(2026, 12, 23, 8));

    // Solo lunes (1): en 7 días desde el martes cae el lunes 28.
    final lunes = proximasFechasAviso(ahora, '08:00', [1]);
    expect(lunes, [DateTime(2026, 12, 28, 8)]);
  });

  test('la rutina de partida cubre los ocho momentos', () {
    expect(rutinaMedicion.map((x) => x.$1).toSet(), {
      'ayunas',
      'antes_desayuno',
      'despues_desayuno',
      'antes_comida',
      'despues_comida',
      'antes_cena',
      'despues_cena',
      'antes_dormir',
    });
  });

  test('el momento del recordatorio se guarda y los antiguos no se rompen', () {
    final r = Recordatorio('r1',
        nombre: 'Medir glucosa', hora: '08:00', tipo: 'glucemia', momento: 'ayunas');
    expect(Recordatorio.deMapa('r1', r.aMapa()).momento, 'ayunas');

    final antiguo = Recordatorio.deMapa('r2', {'nombre': 'Medir', 'hora': '09:00', 'tipo': 'glucemia'});
    expect(antiguo.momento, '');
    expect(antiguo.aMapa().containsKey('momento'), isFalse);
  });
}
