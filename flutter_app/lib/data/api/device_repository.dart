import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/health_status.dart';
import '../models/paginated_response.dart';
import '../models/robot_device.dart';
import 'api_client.dart';

/// Repository contract for FE1 (Devices & Settings) REST endpoints.
abstract class DeviceRepository {
  Future<HealthStatus> checkHealth();

  Future<PaginatedResponse<RobotDevice>> listDevices({
    int page = 1,
    int pageSize = 20,
  });

  Future<RobotDevice> createDevice(RobotDeviceCreateInput input);

  Future<RobotDevice> getDevice(String deviceId);

  Future<RobotDevice> updateDevice(
    String deviceId,
    RobotDeviceUpdateInput input,
  );

  Future<void> deleteDevice(String deviceId);

  Future<Map<String, dynamic>> dispatchSpeakText(
    String deviceId,
    String text, {
    String? voice,
  });
}

class HttpDeviceRepository implements DeviceRepository {
  HttpDeviceRepository(this._dio);

  final Dio _dio;

  @override
  Future<HealthStatus> checkHealth() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/api/v1/health/');
      return HealthStatus.fromJson(res.data ?? const {});
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<PaginatedResponse<RobotDevice>> listDevices({
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/api/v1/devices/',
        queryParameters: {'page': page, 'page_size': pageSize},
      );
      return PaginatedResponse.fromJson(
        res.data ?? const {},
        RobotDevice.fromJson,
      );
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<RobotDevice> createDevice(RobotDeviceCreateInput input) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/api/v1/devices/',
        data: input.toJson(),
      );
      return RobotDevice.fromJson(res.data ?? const {});
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<RobotDevice> getDevice(String deviceId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/',
      );
      return RobotDevice.fromJson(res.data ?? const {});
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<RobotDevice> updateDevice(
    String deviceId,
    RobotDeviceUpdateInput input,
  ) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/',
        data: input.toJson(),
      );
      return RobotDevice.fromJson(res.data ?? const {});
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<void> deleteDevice(String deviceId) async {
    try {
      await _dio.delete<void>('/api/v1/devices/$deviceId/');
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<Map<String, dynamic>> dispatchSpeakText(
    String deviceId,
    String text, {
    String? voice,
  }) async {
    try {
      final payload = <String, dynamic>{'text': text};
      if (voice != null && voice.trim().isNotEmpty) {
        payload['voice'] = voice.trim();
      }
      final res = await _dio.post<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/commands/',
        data: {
          'command_type': 'speak_text',
          'payload': payload,
        },
      );
      return res.data ?? const {};
    } catch (e) {
      throw mapDioError(e);
    }
  }
}

final deviceRepositoryProvider = Provider<DeviceRepository>((ref) {
  return HttpDeviceRepository(ref.watch(dioProvider));
});
