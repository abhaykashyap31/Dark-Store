import 'package:dio/dio.dart';

import '../config/app_config.dart';
import 'api_exception.dart';
import 'api_response.dart';

ApiException mapDioError(DioException e, {required String fallback}) {
  if (_isUnreachable(e)) {
    return ApiException(
      message:
          'Cannot reach API Gateway at ${AppConfig.apiBaseUrl}. '
          'Start Auth (8081) + Gateway (8080), enable CORS for '
          'http://localhost:5000, or run with USE_MOCK_APIS=true.',
      code: 'NETWORK_ERROR',
    );
  }

  final data = e.response?.data;
  final code = apiErrorCode(data);
  final message = apiErrorMessage(data) ?? e.message ?? fallback;
  return ApiException(
    message: message,
    statusCode: e.response?.statusCode,
    code: code,
  );
}

bool _isUnreachable(DioException e) {
  if (e.type == DioExceptionType.connectionError ||
      e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.receiveTimeout ||
      e.type == DioExceptionType.sendTimeout) {
    return true;
  }
  if (e.response != null) return false;
  final text = '${e.message}'.toLowerCase();
  return text.contains('xmlhttprequest') ||
      text.contains('cors') ||
      text.contains('connection errored') ||
      text.contains('failed host lookup') ||
      text.contains('connection refused');
}
