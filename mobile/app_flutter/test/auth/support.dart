import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:ocr_proy/core/config/api_config.dart';
import 'package:ocr_proy/core/network/auth_api_client.dart';
import 'package:ocr_proy/core/security/token_storage.dart';

typedef RequestHandler = Future<ResponseBody> Function(RequestOptions options);

class FunctionAdapter implements HttpClientAdapter {
  FunctionAdapter(this.handle);

  final RequestHandler handle;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handle(options);

  @override
  void close({bool force = false}) {}
}

class MemoryTokenStorage implements TokenStorage {
  MemoryTokenStorage({this.accessToken, this.refreshToken});

  String? accessToken;
  String? refreshToken;
  bool failRead = false;
  bool failWrite = false;
  bool failClear = false;

  @override
  Future<String?> readAccessToken() async {
    if (failRead) throw Exception('secure read failed');
    return accessToken;
  }

  @override
  Future<String?> readRefreshToken() async {
    if (failRead) throw Exception('secure read failed');
    return refreshToken;
  }

  @override
  Future<void> saveTokens(String accessToken, String refreshToken) async {
    if (failWrite) throw Exception('secure write failed');
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<void> clear() async {
    if (failClear) throw Exception('secure delete failed');
    accessToken = null;
    refreshToken = null;
  }
}

AuthApiClient createAuthApiClient({
  required MemoryTokenStorage tokenStorage,
  required HttpClientAdapter adapter,
  HttpClientAdapter? refreshAdapter,
}) {
  final config = ApiConfig.fromEnvironment(value: 'http://localhost:3000');
  final dio = Dio(BaseOptions(baseUrl: config.baseUrl))
    ..httpClientAdapter = adapter;
  final refreshDio = Dio(BaseOptions(baseUrl: config.baseUrl))
    ..httpClientAdapter = refreshAdapter ?? adapter;
  return AuthApiClient(
    config: config,
    tokenStorage: tokenStorage,
    dio: dio,
    refreshDio: refreshDio,
  );
}

ResponseBody jsonResponse(
  Object? value, {
  int statusCode = 200,
}) => ResponseBody.fromString(
  value == null ? '' : jsonEncode(value),
  statusCode,
  headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
);

Map<String, dynamic> authResponseJson({
  String accessToken = 'access-1',
  String refreshToken = 'refresh-1',
}) => {
  'accessToken': accessToken,
  'refreshToken': refreshToken,
  'tokenType': 'Bearer',
  'expiresIn': 900,
  'user': {
    'id': 'user-1',
    'workshopId': 'workshop-1',
    'role': 'OWNER',
    'name': 'Ana',
    'email': 'ana@example.com',
  },
};

Map<String, dynamic> currentUserJson() => {
  'userId': 'user-1',
  'workshopId': 'workshop-1',
  'role': 'OWNER',
};

Map<String, dynamic> decodeRequestBody(RequestOptions options) {
  final data = options.data;
  if (data is Map<String, dynamic>) return data;
  if (data is String) {
    final decoded = jsonDecode(data);
    if (decoded is Map<String, dynamic>) return decoded;
  }
  throw StateError('Unexpected request body.');
}
