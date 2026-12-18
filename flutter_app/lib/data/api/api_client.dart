import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/app_preferences.dart';

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final bool isNetworkError;

  @override
  String toString() => message;
}

/// Shared Dio client wired to the user's configured `baseUrl`.
final dioProvider = Provider<Dio>((ref) {
  final baseUrl = ref.watch(
    appPreferencesProvider.select((s) => s.normalizedBaseUrl),
  );

  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 10),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );

  return dio;
});

/// Extracts a concise human-readable error message from a DioException / DRF response.
ApiException mapDioError(Object error) {
  if (error is ApiException) return error;
  if (error is DioException) {
    final status = error.response?.statusCode;
    final data = error.response?.data;

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError) {
      return const ApiException(
        'Cannot reach the ALLABORT server. Check the URL and network.',
        isNetworkError: true,
      );
    }

    if (data is Map<String, dynamic>) {
      if (data['detail'] != null) {
        return ApiException(data['detail'].toString(), statusCode: status);
      }
      final parts = <String>[];
      data.forEach((key, value) {
        if (value is List && value.isNotEmpty) {
          parts.add('$key: ${value.first}');
        } else if (value != null) {
          parts.add('$key: $value');
        }
      });
      if (parts.isNotEmpty) {
        return ApiException(parts.join(' · '), statusCode: status);
      }
    }

    return ApiException(
      error.message ?? 'Request failed (HTTP ${status ?? 'unknown'})',
      statusCode: status,
    );
  }
  return ApiException(error.toString());
}
