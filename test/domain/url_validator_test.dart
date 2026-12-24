import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/features/media/domain/services/url_validator.dart';

void main() {
  const validator = UrlValidator();

  group('UrlValidator', () {
    test('acepta URLs http y https válidas', () {
      const inputs = <String>[
        'https://example.com/video',
        'http://example.org/path/to/content?id=123&t=10',
        'https://sub.domain.example.net:8443/a/b',
        '  https://example.com/con-espacios  ',
      ];
      for (final input in inputs) {
        final result = validator.validate(input);
        expect(result.isValid, isTrue, reason: input);
        expect(result.uri, isNotNull, reason: input);
        expect(result.error, isNull, reason: input);
      }
    });

    test('recorta espacios alrededor de la URL', () {
      final result = validator.validate('  https://example.com/a  ');
      expect(result.isValid, isTrue);
      expect(result.uri.toString(), 'https://example.com/a');
    });

    test('rechaza entradas vacías', () {
      for (final input in <String>['', '   ']) {
        final result = validator.validate(input);
        expect(result.isValid, isFalse);
        expect(result.error, contains('Ingresa un enlace'));
      }
    });

    test('rechaza esquemas distintos de http(s)', () {
      for (final input in <String>[
        'ftp://example.com/file',
        'javascript:alert(1)',
        'file:///tmp/video.mp4',
        'data:text/plain;base64,abc',
        'example.com/sin-esquema',
      ]) {
        final result = validator.validate(input);
        expect(result.isValid, isFalse, reason: input);
        expect(result.uri, isNull, reason: input);
      }
    });

    test('rechaza URLs sin host válido', () {
      for (final input in <String>[
        'https://',
        'http:///ruta',
        'https://?x=1',
      ]) {
        final result = validator.validate(input);
        expect(result.isValid, isFalse, reason: input);
      }
    });

    test('rechaza credenciales incrustadas', () {
      final result = validator.validate(
        'https://usuario:clave@example.com/video',
      );
      expect(result.isValid, isFalse);
      expect(result.error, contains('credenciales'));
    });
  });
}
