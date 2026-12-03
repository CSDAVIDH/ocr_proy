import 'package:flutter_test/flutter_test.dart';

import 'package:ocr_proy/core/config/api_config.dart';

void main() {
  group('ApiConfig', () {
    test('accepts supported local development URLs', () {
      for (final url in [
        'http://localhost:3000',
        'http://10.0.2.2:3000',
        'http://192.168.1.20:3000',
      ]) {
        expect(ApiConfig.fromEnvironment(value: url).baseUrl, url);
      }
    });

    test('accepts HTTPS production URL and normalizes its trailing slash', () {
      expect(
        ApiConfig.fromEnvironment(value: 'https://api.example.com/').baseUrl,
        'https://api.example.com',
      );
    });

    test('rejects a missing URL', () {
      expect(
        () => ApiConfig.fromEnvironment(value: '  '),
        throwsA(isA<ApiConfigurationException>()),
      );
    });

    test('rejects public HTTP and URL components outside the API origin', () {
      for (final url in [
        'http://api.example.com',
        'https://user:password@api.example.com',
        'https://api.example.com/api/v1',
        'https://api.example.com?debug=true',
      ]) {
        expect(
          () => ApiConfig.fromEnvironment(value: url),
          throwsA(isA<ApiConfigurationException>()),
          reason: url,
        );
      }
    });
  });
}
