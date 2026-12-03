class ApiConfig {
  ApiConfig._(this.baseUrl);

  final String baseUrl;

  static ApiConfig fromEnvironment({String? value}) {
    final configured = (value ?? const String.fromEnvironment('API_BASE_URL'))
        .trim();
    if (configured.isEmpty) {
      throw const ApiConfigurationException(
        'API_BASE_URL não foi configurada. Inicie o app com --dart-define=API_BASE_URL=...',
      );
    }

    final uri = Uri.tryParse(configured);
    if (uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty ||
        !{'http', 'https'}.contains(uri.scheme.toLowerCase()) ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      throw const ApiConfigurationException(
        'API_BASE_URL deve ser uma URL HTTP(S) válida, sem caminho, usuário ou parâmetros.',
      );
    }

    if (uri.scheme.toLowerCase() == 'http' && !_isLocalHost(uri.host)) {
      throw const ApiConfigurationException(
        'Conexões HTTP só são permitidas para desenvolvimento local. Use HTTPS fora da rede local.',
      );
    }

    return ApiConfig._('${uri.scheme.toLowerCase()}://${uri.authority}');
  }

  static bool _isLocalHost(String host) {
    final normalized = host.toLowerCase();
    if (normalized == 'localhost' ||
        normalized == '10.0.2.2' ||
        normalized == '::1' ||
        normalized == '0:0:0:0:0:0:0:1') {
      return true;
    }

    final octets = normalized.split('.');
    if (octets.length != 4) return false;
    final values = octets.map(int.tryParse).toList();
    if (values.any((value) => value == null || value < 0 || value > 255)) {
      return false;
    }

    final first = values[0]!;
    final second = values[1]!;
    return first == 10 ||
        first == 127 ||
        (first == 192 && second == 168) ||
        (first == 172 && second >= 16 && second <= 31);
  }
}

class ApiConfigurationException implements Exception {
  const ApiConfigurationException(this.message);

  final String message;

  @override
  String toString() => message;
}
