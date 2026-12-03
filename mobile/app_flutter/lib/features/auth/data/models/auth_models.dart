enum SessionStatus {
  initializing,
  authenticated,
  unauthenticated,
  loading,
  error,
}

class AuthTokens {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.expiresIn,
  });

  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int expiresIn;

  factory AuthTokens.fromJson(Map<String, dynamic> json) {
    final accessToken = json['accessToken'];
    final refreshToken = json['refreshToken'];
    final tokenType = json['tokenType'];
    final expiresIn = json['expiresIn'];
    if (accessToken is! String ||
        refreshToken is! String ||
        tokenType is! String ||
        expiresIn is! num) {
      throw const FormatException('Resposta de autenticação inválida.');
    }
    return AuthTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
      tokenType: tokenType,
      expiresIn: expiresIn.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'tokenType': tokenType,
    'expiresIn': expiresIn,
  };
}

class WorkshopInfo {
  const WorkshopInfo({required this.id, required this.name, this.role});

  final String id;
  final String name;
  final String? role;

  factory WorkshopInfo.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) {
      throw const FormatException('Dados do ateliê inválidos.');
    }
    return WorkshopInfo(
      id: id,
      name: name,
      role: json['role'] is String ? json['role'] as String : null,
    );
  }
}

class AuthenticatedUser {
  const AuthenticatedUser({
    required this.id,
    required this.workshopId,
    required this.role,
    this.name,
    this.email,
    this.workshop,
  });

  final String id;
  final String workshopId;
  final String role;
  final String? name;
  final String? email;
  final WorkshopInfo? workshop;

  factory AuthenticatedUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'] ?? json['userId'];
    final workshopId = json['workshopId'] ?? _nestedWorkshopId(json['workshop']);
    final role = json['role'] ?? _nestedRole(json['workshop']);
    if (id is! String || workshopId is! String || role is! String) {
      throw const FormatException('Dados do usuário autenticado inválidos.');
    }
    final workshopJson = json['workshop'];
    return AuthenticatedUser(
      id: id,
      workshopId: workshopId,
      role: role,
      name: json['name'] is String ? json['name'] as String : null,
      email: json['email'] is String ? json['email'] as String : null,
      workshop: workshopJson is Map<String, dynamic>
          ? WorkshopInfo.fromJson(workshopJson)
          : null,
    );
  }

  static String? _nestedWorkshopId(Object? workshop) =>
      workshop is Map<String, dynamic> && workshop['id'] is String
      ? workshop['id'] as String
      : null;

  static String? _nestedRole(Object? workshop) =>
      workshop is Map<String, dynamic> && workshop['role'] is String
      ? workshop['role'] as String
      : null;
}

class AuthResponse {
  const AuthResponse({required this.tokens, required this.user});

  final AuthTokens tokens;
  final AuthenticatedUser user;

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    final userJson = json['user'];
    if (userJson is! Map<String, dynamic>) {
      throw const FormatException('Resposta de autenticação inválida.');
    }
    return AuthResponse(
      tokens: AuthTokens.fromJson(json),
      user: AuthenticatedUser.fromJson(userJson),
    );
  }
}

class RegisterData {
  const RegisterData({
    required this.name,
    required this.email,
    required this.password,
    required this.workshopName,
  });

  final String name;
  final String email;
  final String password;
  final String workshopName;

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'email': email.trim().toLowerCase(),
    'password': password,
    'workshopName': workshopName.trim(),
  };
}

class LoginData {
  const LoginData({required this.email, required this.password});

  final String email;
  final String password;

  Map<String, dynamic> toJson() => {
    'email': email.trim().toLowerCase(),
    'password': password,
  };
}

class CurrentUserContext {
  const CurrentUserContext({
    required this.userId,
    required this.workshopId,
    required this.role,
  });

  final String userId;
  final String workshopId;
  final String role;

  factory CurrentUserContext.fromJson(Map<String, dynamic> json) {
    final userId = json['userId'];
    final workshopId = json['workshopId'];
    final role = json['role'];
    if (userId is! String || workshopId is! String || role is! String) {
      throw const FormatException('Resposta de /auth/me inválida.');
    }
    return CurrentUserContext(
      userId: userId,
      workshopId: workshopId,
      role: role,
    );
  }

  AuthenticatedUser toAuthenticatedUser() => AuthenticatedUser(
    id: userId,
    workshopId: workshopId,
    role: role,
  );
}
