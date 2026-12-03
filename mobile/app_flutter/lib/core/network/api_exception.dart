import 'package:dio/dio.dart';

enum ApiFailureType { connection, unauthorized, conflict, server, unexpected }

class ApiException implements Exception {
  const ApiException({
    required this.type,
    required this.message,
    this.statusCode,
  });

  final ApiFailureType type;
  final String message;
  final int? statusCode;

  factory ApiException.fromDio(DioException error) {
    final status = error.response?.statusCode;
    final body = error.response?.data;
    final serverMessage = body is Map<String, dynamic> ? body['message'] : null;
    final message = serverMessage is String
        ? serverMessage
        : serverMessage is List
        ? serverMessage.whereType<String>().join(' ')
        : null;
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return const ApiException(
        type: ApiFailureType.connection,
        message:
            'Não foi possível conectar ao servidor. Verifique a rede e tente novamente.',
      );
    }
    final type = status == 401
        ? ApiFailureType.unauthorized
        : status == 409
        ? ApiFailureType.conflict
        : status != null && status >= 500
        ? ApiFailureType.server
        : ApiFailureType.unexpected;
    return ApiException(
      type: type,
      statusCode: status,
      message: message ?? _defaultMessage(type),
    );
  }

  String get userMessage => switch (type) {
    ApiFailureType.connection =>
      'Não foi possível conectar ao servidor. Confira sua conexão.',
    ApiFailureType.unauthorized => 'E-mail ou senha incorretos.',
    ApiFailureType.conflict => 'Este e-mail já está cadastrado.',
    ApiFailureType.server =>
      'O servidor está temporariamente indisponível. Tente novamente.',
    ApiFailureType.unexpected =>
      'Não foi possível concluir a solicitação. Tente novamente.',
  };

  static String _defaultMessage(ApiFailureType type) => switch (type) {
    ApiFailureType.connection => 'Falha de conexão.',
    ApiFailureType.unauthorized => 'Não autorizado.',
    ApiFailureType.conflict => 'Conflito de dados.',
    ApiFailureType.server => 'Erro no servidor.',
    ApiFailureType.unexpected => 'Resposta inesperada do servidor.',
  };

  @override
  String toString() => message;
}
