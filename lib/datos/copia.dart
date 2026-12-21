import 'modelos.dart';

/// Comprobación de una copia de seguridad SIN importarla.
///
/// Sirve para dos cosas: enseñar qué trae un archivo antes de importarlo y
/// verificar que la copia automática se puede restaurar (se descifra y cada
/// registro se puede leer con los modelos actuales).
class RevisionCopia {
  final Map<String, int> conteos;
  final List<String> errores;
  final bool tienePerfil;

  const RevisionCopia(this.conteos, this.errores, this.tienePerfil);

  bool get valida => errores.isEmpty && (conteos.isNotEmpty || tienePerfil);

  int get total => conteos.values.fold(0, (s, n) => s + n);

  String get resumen {
    if (!valida) {
      return errores.isEmpty
          ? 'La copia no trae datos de GluControl.'
          : 'Copia no válida: ${errores.join('; ')}';
    }
    final partes = [
      for (final e in conteos.entries) '${e.value} ${nombreColeccion(e.key)}',
      if (tienePerfil) 'perfil',
    ];
    return 'Copia comprobada: ${partes.join(', ')}.';
  }

  static String nombreColeccion(String c) => switch (c) {
        'lecturas' => 'glucemias',
        'hba1c' => 'HbA1c',
        'vitales' => 'registros de peso/tensión',
        'comidas' => 'comidas',
        'medicamentos' => 'medicamentos',
        'tomas' => 'tomas',
        'recordatorios' => 'recordatorios',
        'citas' => 'citas',
        'informes' => 'informes',
        _ => 'contactos',
      };
}

/// Alias de colecciones en las copias v4/v9 (HTML) y v10 (esta app).
const _equivalencias = <String, List<String>>{
  'lecturas': ['GL', 'gl', 'lecturas'],
  'hba1c': ['HB', 'hb', 'hba1c'],
  'vitales': ['VT', 'vt', 'vitales'],
  'comidas': ['AL', 'al', 'comidas'],
  'medicamentos': ['ME', 'me', 'medicamentos'],
  'tomas': ['TM', 'tm', 'tomas'],
  'recordatorios': ['RE', 're', 'recordatorios'],
  'citas': ['CI', 'ci', 'citas'],
  'informes': ['IN', 'in', 'informes'],
  'contactos': ['CONT', 'cont', 'contactos'],
};

Registro _leer(String coleccion, String id, Map m) => switch (coleccion) {
      'lecturas' => Lectura.deMapa(id, m),
      'hba1c' => Hba1c.deMapa(id, m),
      'vitales' => Vital.deMapa(id, m),
      'comidas' => Comida.deMapa(id, m),
      'medicamentos' => Medicamento.deMapa(id, m),
      'tomas' => Toma.deMapa(id, m),
      'recordatorios' => Recordatorio.deMapa(id, m),
      'citas' => Cita.deMapa(id, m),
      'informes' => Informe.deMapa(id, m),
      _ => Contacto.deMapa(id, m),
    };

/// Revisa la copia ya decodificada. No escribe nada en ningún sitio.
RevisionCopia revisarCopia(Map<String, dynamic> j) {
  final conteos = <String, int>{};
  final errores = <String>[];

  for (final e in _equivalencias.entries) {
    Object? lista;
    for (final k in e.value) {
      if (j[k] != null) {
        lista = j[k];
        break;
      }
    }
    if (lista == null) continue;
    if (lista is! List) {
      errores.add('${RevisionCopia.nombreColeccion(e.key)} no es una lista');
      continue;
    }
    var n = 0;
    for (final x in lista) {
      if (x is! Map) {
        errores.add('un registro de ${RevisionCopia.nombreColeccion(e.key)} no se puede leer');
        continue;
      }
      try {
        final m = Map<String, dynamic>.from(x);
        final id = (m.remove('id') ?? '').toString();
        // Leer y volver a serializar: si el modelo lo acepta, la
        // restauración de ese registro también lo aceptará.
        _leer(e.key, id.isEmpty ? 'sin-id' : id, m).aMapa();
        n++;
      } catch (_) {
        errores.add('un registro de ${RevisionCopia.nombreColeccion(e.key)} no se puede leer');
      }
    }
    if (n > 0) conteos[e.key] = n;
  }

  final perfil = j['perfil'];
  final cfg = j['cfg'];
  final tienePerfil = (perfil is Map && perfil.isNotEmpty) ||
      (cfg is Map && cfg.isNotEmpty);
  if (perfil != null && perfil is! Map) errores.add('el perfil no se puede leer');

  return RevisionCopia(conteos, errores, tienePerfil);
}
