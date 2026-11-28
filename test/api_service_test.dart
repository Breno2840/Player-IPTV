import 'package:flutter_test/flutter_test.dart';
import 'package:player_iptv/services/api_service.dart';

void main() {
  group('ApiService.endpoint', () {
    test('appends channels and removes trailing slash', () {
      final uri = ApiService.endpoint('https://example.test/');
      expect(uri.toString(), 'https://example.test/channels');
    });

    test('accepts an explicit HTTP source', () {
      final uri = ApiService.endpoint('http://iptv.example.test');
      expect(uri.scheme, 'http');
      expect(uri.path, '/channels');
    });

    test('rejects a URL without a supported scheme', () {
      expect(() => ApiService.endpoint('example.test'), throwsA(isA<ApiException>()));
    });
  });
}
