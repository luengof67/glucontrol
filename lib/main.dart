import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'datos/datos.dart';
import 'services/avisos.dart';
import 'services/fb.dart';
import 'ui/login.dart';
import 'ui/marco.dart';
import 'ui/tema.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _Arranque());
}

/// Prepara Firebase con la espera a la vista: texto claro, límite de
/// tiempo y botón de reintentar, para que la app nunca se quede en una
/// pantalla en blanco o girando sin salida.
class _Arranque extends StatefulWidget {
  const _Arranque();

  @override
  State<_Arranque> createState() => _ArranqueState();
}

class _ArranqueState extends State<_Arranque> {
  late Future<void> _preparacion;

  @override
  void initState() {
    super.initState();
    _preparacion = _preparar();
  }

  Future<void> _preparar() async {
    await Fb.iniciar().timeout(const Duration(seconds: 12));
    await initializeDateFormatting('es_ES', null)
        .timeout(const Duration(seconds: 5));
    // Los avisos no deben bloquear el arranque.
    try {
      await Avisos.iniciar().timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _preparacion,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: Tema.tema,
              home: const Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Tema.acento),
                      SizedBox(height: 16),
                      Text('Abriendo GluControl…'),
                    ],
                  ),
                ),
              ),
            );
          }
          if (snap.hasError) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: Tema.tema,
              home: Scaffold(
                appBar: AppBar(title: const Text('GLUCONTROL')),
                body: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'GluControl no ha podido arrancar. Revisa tu '
                        'conexión y vuelve a intentarlo.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () =>
                            setState(() => _preparacion = _preparar()),
                        child: const Text('Reintentar'),
                      ),
                      const SizedBox(height: 16),
                      SelectableText(
                        '${snap.error}',
                        style: const TextStyle(
                            fontSize: 11, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          return const GluControlApp();
        },
      );
}

class GluControlApp extends StatelessWidget {
  const GluControlApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'GluControl',
        debugShowCheckedModeBanner: false,
        theme: Tema.tema,
        locale: const Locale('es', 'ES'),
        supportedLocales: const [Locale('es', 'ES')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const _Portero(),
      );
}

/// Con sesión → la app. Sin sesión → acceso (la contraseña no se guarda;
/// la sesión la mantiene Firebase). Si la comprobación tarda más de
/// 12 segundos, se ofrece ir al acceso en vez de girar para siempre.
class _Portero extends StatefulWidget {
  const _Portero();

  @override
  State<_Portero> createState() => _PorteroState();
}

class _PorteroState extends State<_Portero> {
  bool _tarda = false;
  bool _irAlAcceso = false;
  Timer? _temporizador;

  @override
  void initState() {
    super.initState();
    _temporizador = Timer(const Duration(seconds: 12), () {
      if (mounted) setState(() => _tarda = true);
    });
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: Fb.auth.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              !_irAlAcceso) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Tema.acento),
                      const SizedBox(height: 16),
                      const Text('Comprobando tu sesión…'),
                      if (_tarda) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Está tardando más de lo normal. Puedes entrar '
                          'con tu correo y contraseña.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () =>
                              setState(() => _irAlAcceso = true),
                          child: const Text('Ir al acceso'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }
          final u = snap.data;
          if (u != null) {
            Datos.i.iniciar(u.uid);
            return const Marco();
          }
          Datos.i.parar();
          return const Login();
        },
      );
}
