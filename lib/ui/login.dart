import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../services/fb.dart';

/// Pantalla de acceso. La cuenta se crea desde la consola de Firebase,
/// aquí solo se inicia sesión (no hay registro).
///
/// La contraseña NO se guarda en el dispositivo: se apoya en la sesión
/// de Firebase, que ya persiste sola. Solo se recuerda el correo para
/// rellenarlo, y la contraseña guardada por versiones anteriores se
/// borra al abrir esta pantalla.
class Login extends StatefulWidget {
  const Login({super.key});

  @override
  State<Login> createState() => _LoginState();
}

/// Solo recuerda el correo para rellenar el acceso. Nunca la contraseña:
/// la sesión la mantiene Firebase.
class CredencialesGuardadas {
  static const _almacen = FlutterSecureStorage();
  static const _kEmail = 'gc_email';
  static const _kPasswordAntigua = 'gc_password';

  /// Borra la contraseña que guardaban las versiones anteriores.
  static Future<void> borrarPasswordAntigua() =>
      _almacen.delete(key: _kPasswordAntigua);

  static Future<void> guardar(String email) async {
    await borrarPasswordAntigua();
    await _almacen.write(key: _kEmail, value: email);
  }

  static Future<void> borrar() async {
    await _almacen.delete(key: _kEmail);
    await borrarPasswordAntigua();
  }

  static Future<String?> leerEmail() async {
    await borrarPasswordAntigua();
    return _almacen.read(key: _kEmail);
  }
}

class _LoginState extends State<Login> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _cargando = false;
  bool _recordar = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    CredencialesGuardadas.leerEmail().then((email) {
      if (mounted && email != null && _email.text.isEmpty) {
        _email.text = email;
      }
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    final email = _email.text.trim();
    final password = _password.text;
    try {
      await Fb.auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (_recordar) {
        await CredencialesGuardadas.guardar(email);
      } else {
        await CredencialesGuardadas.borrar();
      }
      // No navegamos: el "portero" del arranque detecta la sesión y entra solo.
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _mensaje(e.code));
    } catch (e) {
      setState(() => _error = 'No se pudo iniciar sesión. Revisa tu conexión.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  String _mensaje(String code) => switch (code) {
        'invalid-email' => 'El correo no es válido.',
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' =>
          'Correo o contraseña incorrectos.',
        'network-request-failed' => 'Sin conexión a internet.',
        'too-many-requests' => 'Demasiados intentos. Espera un momento.',
        _ => 'No se pudo iniciar sesión ($code).',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset('assets/icono.png', width: 72, height: 72)),
              const SizedBox(height: 12),
              Text('GLUCONTROL',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(letterSpacing: 2, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('Entra con la misma cuenta de ComparaPrecios.\nTus datos de salud solo los ves tú.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 13)),
              const SizedBox(height: 32),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Correo',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                onSubmitted: (_) => _entrar(),
                decoration: const InputDecoration(
                  labelText: 'Contraseña',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
              const SizedBox(height: 4),
              CheckboxListTile(
                value: _recordar,
                onChanged: (v) => setState(() => _recordar = v ?? true),
                title: const Text('Recordar mi correo',
                    style: TextStyle(fontSize: 14)),
                subtitle: const Text(
                  'La contraseña no se guarda en el dispositivo; '
                  'la sesión la mantiene Firebase',
                  style: TextStyle(fontSize: 11),
                ),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!,
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _cargando ? null : _entrar,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: _cargando
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Entrar'),
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}
