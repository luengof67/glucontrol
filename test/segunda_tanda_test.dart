import 'package:flutter_test/flutter_test.dart';
import 'package:glucontrol/datos/copia.dart';
import 'package:glucontrol/datos/datos.dart';
import 'package:glucontrol/datos/modelos.dart';
import 'package:glucontrol/services/ia.dart';
import 'package:glucontrol/services/informe_pdf.dart';
import 'package:glucontrol/services/limite_ia.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('el tope diario de IA se reinicia al cambiar el día', () {
    expect(LimiteIA.usoDeHoy('2026-12-21', 7, '2026-12-21'), 7);
    expect(LimiteIA.usoDeHoy('2026-12-20', 7, '2026-12-21'), 0);
    expect(LimiteIA.usoDeHoy(null, null, '2026-12-21'), 0);
    expect(LimiteIA.puedeUsar(LimiteIA.limiteDiario - 1), isTrue);
    expect(LimiteIA.puedeUsar(LimiteIA.limiteDiario), isFalse);
    expect(LimiteIA.restantes(LimiteIA.limiteDiario + 5), 0);
  });

  test('el modelo antiguo por defecto pasa al barato y el elegido se respeta', () {
    expect(IA.modeloEfectivo(''), Perfil.modeloIAPorDefecto);
    expect(IA.modeloEfectivo(Perfil.modeloIAAnterior), Perfil.modeloIAPorDefecto);
    expect(Perfil.modeloIAPorDefecto, contains('haiku'));
    expect(IA.modeloEfectivo('claude-sonnet-5-5'), Perfil.modeloIAPorDefecto);
    expect(IA.modeloEfectivo('otro-modelo'), 'otro-modelo');
  });

  test('el contexto IA no lleva fecha de nacimiento ni contenido de informes', () {
    final d = Datos.i;
    d.perfil = Perfil(nombre: 'NombreSecreto', fechaNac: '1970-01-02', medico: 'MedicoSecreto');
    d.informes = [
      Informe('i1', fecha: '2026-12-01', titulo: 'Analítica', contenido: 'CONTENIDO_SECRETO'),
    ];
    d.lecturas = [
      for (var i = 0; i < 30; i++)
        Lectura('l$i', fecha: hoyTexto(), hora: '08:00', momento: 'ayunas', valor: 100 + i),
    ];
    final c = IA.contexto(d);
    expect(c.contains('1970'), isFalse);
    expect(c.contains('NombreSecreto'), isFalse);
    expect(c.contains('MedicoSecreto'), isFalse);
    expect(c.contains('CONTENIDO_SECRETO'), isFalse);
    expect(c.contains('Analítica'), isTrue);
    // Últimas 20 medidas, no 30.
    expect('mg/dL'.allMatches(c).length, lessThan(30));
    d.informes = [];
    d.lecturas = [];
    d.perfil = Perfil();
  });

  test('revisarCopia acepta una copia v10 y rechaza registros ilegibles', () {
    final buena = revisarCopia({
      'app': 'GluControl',
      'version': 10,
      'perfil': {'nombre': 'Jose', 'tipo': 'Tipo 2'},
      'lecturas': [
        {'id': 'a', 'fecha': '2026-12-20', 'hora': '08:00', 'momento': 'ayunas', 'valor': 110},
        {'id': 'b', 'fecha': '2026-12-21', 'hora': '08:00', 'momento': 'ayunas', 'valor': 105},
      ],
      'medicamentos': [
        {'id': 'm', 'nombre': 'Metformina', 'dosis': '850 mg'},
      ],
    });
    expect(buena.valida, isTrue);
    expect(buena.conteos['lecturas'], 2);
    expect(buena.resumen, contains('2 glucemias'));

    final mala = revisarCopia({
      'lecturas': 'no-es-lista',
    });
    expect(mala.valida, isFalse);

    final vacia = revisarCopia({'app': 'Otra'});
    expect(vacia.valida, isFalse);
  });

  test('revisarCopia entiende los alias de las copias antiguas', () {
    final r = revisarCopia({
      'gl': [
        {'id': 1, 'fecha': '2026-01-01', 'hora': '08:00', 'momento': 'ayunas', 'valor': 120},
      ],
    });
    expect(r.valida, isTrue);
    expect(r.conteos['lecturas'], 1);
  });

  test('el resumen médico es un PDF de una página', () async {
    final d = Datos.i;
    d.perfil = Perfil(nombre: 'Jose');
    d.lecturas = [
      Lectura('a', fecha: hoyTexto(), hora: '08:00', momento: 'ayunas', valor: 65),
      Lectura('b', fecha: hoyTexto(), hora: '14:00', momento: 'despues_comida', valor: 150),
    ];
    d.medicamentos = [
      Medicamento('m', nombre: 'Metformina', dosis: '850 mg', horarios: ['08:00']),
    ];
    final bytes = await InformePdf.generarResumenUnaPagina(d, dias: 90);
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    // Una sola página: un único objeto /Type /Page (sin contar /Pages).
    final texto = String.fromCharCodes(bytes);
    expect(RegExp(r'/Type\s*/Page[^s]').allMatches(texto).length, 1);
    d.lecturas = [];
    d.medicamentos = [];
    d.perfil = Perfil();
  });
}
