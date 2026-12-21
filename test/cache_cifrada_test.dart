import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glucontrol/services/cache_cifrada.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  test('la copia cifrada no deja ver los datos y se recupera', () async {
    const plano = '{"perfil":{"nombre":"Jose"},"cols":{"lecturas":{}}}';
    final cifrado = await CacheCifrada.cifrar(plano);
    expect(cifrado.contains('Jose'), isFalse);
    expect(CacheCifrada.esCifrada(cifrado), isTrue);
    expect(await CacheCifrada.descifrar(cifrado), plano);
  });

  test('una copia manipulada o antigua no se descifra', () async {
    final cifrado = await CacheCifrada.cifrar('{"a":1}');
    final manipulado = cifrado.replaceFirst('"datos":"', '"datos":"AAAA');
    expect(await CacheCifrada.descifrar(manipulado), isNull);
    expect(await CacheCifrada.descifrar('{"perfil":{}}'), isNull);
    expect(CacheCifrada.esCifrada('{"perfil":{}}'), isFalse);
  });
}
