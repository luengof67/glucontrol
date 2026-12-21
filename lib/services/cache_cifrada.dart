import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Cifrado de la copia local de datos de salud.
///
/// La clave aleatoria vive en el almacén seguro del dispositivo
/// (Keychain/Keystore/DPAPI según plataforma); el archivo de la copia solo
/// contiene texto cifrado AES-256-GCM con un nonce nuevo en cada escritura.
class CacheCifrada {
  static const _almacen = FlutterSecureStorage();
  static const _kClave = 'gc_cache_key_v1';
  static final _algoritmo = AesGcm.with256bits();

  static Future<SecretKey> _clave() async {
    final guardada = await _almacen.read(key: _kClave);
    if (guardada != null) {
      try {
        final bytes = base64Decode(guardada);
        if (bytes.length == 32) return SecretKey(bytes);
      } catch (_) {
        // Clave dañada: se genera otra y la copia vieja se descarta.
      }
    }
    final aleatorio = Random.secure();
    final bytes = List<int>.generate(32, (_) => aleatorio.nextInt(256));
    await _almacen.write(key: _kClave, value: base64Encode(bytes));
    return SecretKey(bytes);
  }

  /// Cifra [textoPlano] y devuelve el contenido listo para el archivo.
  static Future<String> cifrar(String textoPlano) async {
    final caja = await _algoritmo.encrypt(
      utf8.encode(textoPlano),
      secretKey: await _clave(),
    );
    return jsonEncode({
      'app': 'GluControl',
      'cache': 2,
      'nonce': base64Encode(caja.nonce),
      'datos': base64Encode(caja.cipherText),
      'mac': base64Encode(caja.mac.bytes),
    });
  }

  /// Descifra el contenido del archivo. Devuelve null si no es una copia
  /// cifrada válida (formato antiguo, dañada o manipulada).
  static Future<String?> descifrar(String contenido) async {
    try {
      final j = jsonDecode(contenido) as Map<String, dynamic>;
      if (j['cache'] != 2) return null;
      final caja = SecretBox(
        base64Decode(j['datos'] as String),
        nonce: base64Decode(j['nonce'] as String),
        mac: Mac(base64Decode(j['mac'] as String)),
      );
      final bytes = await _algoritmo.decrypt(caja, secretKey: await _clave());
      return utf8.decode(bytes);
    } catch (_) {
      return null;
    }
  }

  /// ¿Es el contenido una copia cifrada de esta versión?
  static bool esCifrada(String contenido) {
    try {
      final j = jsonDecode(contenido);
      return j is Map && j['cache'] == 2;
    } catch (_) {
      return false;
    }
  }
}
