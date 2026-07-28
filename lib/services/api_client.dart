import 'package:dio/dio.dart';

import 'session_store.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8000',
);

class ApiException implements Exception {
  const ApiException(this.message, {this.isUnauthorized = false});

  final String message;
  final bool isUnauthorized;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient(this.sessionStore, {Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: apiBaseUrl,
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 15),
              sendTimeout: const Duration(seconds: 15),
              headers: {'Accept': 'application/json'},
            ),
          );

  final SessionStore sessionStore;
  final Dio _dio;

  Future<UserSession> login(String identifier, String password) async {
    try {
      final response = await _dio.post<Map<String, Object?>>(
        '/auth/login',
        data: {'identifier': identifier, 'password': password},
      );
      final session = _sessionFromJson(response.data!);
      await sessionStore.write(session);
      return session;
    } on DioException catch (error) {
      throw _friendlyError(error);
    }
  }

  Future<void> logout() async {
    final session = await sessionStore.read();
    if (session != null) {
      try {
        await _authorizedPost<void>(
          '/auth/logout',
          data: {'refresh_token': session.refreshToken},
        );
      } on ApiException {
        // 本地退出不应被网络状态阻止。
      }
    }
    await sessionStore.clear();
  }

  Future<Map<String, Object?>> push(
    List<Map<String, Object?>> operations,
  ) async {
    final response = await _authorizedPost<Map<String, Object?>>(
      '/sync/push',
      data: {'operations': operations},
    );
    return response.data!;
  }

  Future<Map<String, Object?>> pull(int cursor) async {
    final response = await _authorizedGet<Map<String, Object?>>(
      '/sync/pull',
      queryParameters: {'cursor': cursor, 'limit': 200},
    );
    return response.data!;
  }

  Future<Response<T>> _authorizedGet<T>(
    String path, {
    Map<String, Object?>? queryParameters,
  }) {
    return _withAuthorization(
      (token) => _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      ),
    );
  }

  Future<Response<T>> _authorizedPost<T>(String path, {Object? data}) {
    return _withAuthorization(
      (token) => _dio.post<T>(
        path,
        data: data,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      ),
    );
  }

  Future<Response<T>> _withAuthorization<T>(
    Future<Response<T>> Function(String token) request,
  ) async {
    var session = await sessionStore.read();
    if (session == null) {
      throw const ApiException('请先登录', isUnauthorized: true);
    }
    try {
      return await request(session.accessToken);
    } on DioException catch (error) {
      if (error.response?.statusCode != 401) throw _friendlyError(error);
    }

    session = await _refresh(session);
    try {
      return await request(session.accessToken);
    } on DioException catch (error) {
      throw _friendlyError(error);
    }
  }

  Future<UserSession> _refresh(UserSession session) async {
    try {
      final response = await _dio.post<Map<String, Object?>>(
        '/auth/refresh',
        data: {'refresh_token': session.refreshToken},
      );
      final refreshed = _sessionFromJson(response.data!);
      await sessionStore.write(refreshed);
      return refreshed;
    } on DioException catch (error) {
      throw _friendlyError(error);
    }
  }

  UserSession _sessionFromJson(Map<String, Object?> json) {
    final user = json['user']! as Map<String, Object?>;
    return UserSession(
      userId: user['id']! as String,
      username: user['username']! as String,
      accessToken: json['access_token']! as String,
      refreshToken: json['refresh_token']! as String,
    );
  }

  ApiException _friendlyError(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    String? detail;
    if (data is Map && data['detail'] is String) {
      detail = data['detail']! as String;
    }
    if (status == 401) {
      return ApiException(detail ?? '登录已失效，请重新登录', isUnauthorized: true);
    }
    if (status != null) return ApiException(detail ?? '服务器暂时无法处理请求');
    return const ApiException('无法连接服务器，请检查网络后重试');
  }
}
