import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_message.dart';
import '../models/paginated_response.dart';
import '../models/robot_command.dart';
import '../models/robot_event.dart';
import 'api_client.dart';

/// Repository contract for FE4 Commands endpoints.
abstract class CommandsRepository {
  Future<PaginatedResponse<RobotCommand>> listCommands(
    String deviceId, {
    String? status,
    String? commandType,
    int page = 1,
    int pageSize = 20,
  });

  Future<RobotCommand> dispatchCommand(
    String deviceId, {
    required String commandType,
    Map<String, dynamic> payload = const {},
  });

  Future<RobotCommand> updateCommand(
    String deviceId,
    String commandId, {
    String? status,
    Map<String, dynamic>? payload,
    Map<String, dynamic>? responseData,
  });

  Future<void> deleteCommand(String deviceId, String commandId);
}

class HttpCommandsRepository implements CommandsRepository {
  HttpCommandsRepository(this._dio);

  final Dio _dio;

  @override
  Future<PaginatedResponse<RobotCommand>> listCommands(
    String deviceId, {
    String? status,
    String? commandType,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final params = <String, dynamic>{
        'page': page,
        'page_size': pageSize,
      };
      if (status != null && status.isNotEmpty) {
        params['status'] = status;
      }
      if (commandType != null && commandType.isNotEmpty) {
        params['command_type'] = commandType;
      }
      final res = await _dio.get<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/commands/',
        queryParameters: params,
      );
      return PaginatedResponse.fromJson(
        res.data ?? const {},
        RobotCommand.fromJson,
      );
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<RobotCommand> dispatchCommand(
    String deviceId, {
    required String commandType,
    Map<String, dynamic> payload = const {},
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/commands/',
        data: {
          'command_type': commandType,
          'payload': payload,
        },
      );
      return RobotCommand.fromJson(res.data ?? const {});
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<RobotCommand> updateCommand(
    String deviceId,
    String commandId, {
    String? status,
    Map<String, dynamic>? payload,
    Map<String, dynamic>? responseData,
  }) async {
    try {
      final data = <String, dynamic>{};
      if (status != null) data['status'] = status;
      if (payload != null) data['payload'] = payload;
      if (responseData != null) data['response_data'] = responseData;

      final res = await _dio.patch<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/commands/$commandId/',
        data: data,
      );
      return RobotCommand.fromJson(res.data ?? const {});
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<void> deleteCommand(String deviceId, String commandId) async {
    try {
      await _dio.delete<void>(
        '/api/v1/devices/$deviceId/commands/$commandId/',
      );
    } catch (e) {
      throw mapDioError(e);
    }
  }
}

/// Repository contract for FE4 Events endpoints.
abstract class EventsRepository {
  Future<PaginatedResponse<RobotEvent>> listEvents(
    String deviceId, {
    String? eventType,
    int page = 1,
    int pageSize = 20,
  });

  Future<RobotEvent> logEvent(
    String deviceId, {
    required String eventType,
    required String message,
    Map<String, dynamic> metadata = const {},
  });

  Future<ClearResult> purgeEvents(
    String deviceId, {
    String? eventType,
    DateTime? before,
  });
}

class HttpEventsRepository implements EventsRepository {
  HttpEventsRepository(this._dio);

  final Dio _dio;

  @override
  Future<PaginatedResponse<RobotEvent>> listEvents(
    String deviceId, {
    String? eventType,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final params = <String, dynamic>{
        'page': page,
        'page_size': pageSize,
      };
      if (eventType != null && eventType.isNotEmpty) {
        params['event_type'] = eventType;
      }
      final res = await _dio.get<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/events/',
        queryParameters: params,
      );
      return PaginatedResponse.fromJson(
        res.data ?? const {},
        RobotEvent.fromJson,
      );
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<RobotEvent> logEvent(
    String deviceId, {
    required String eventType,
    required String message,
    Map<String, dynamic> metadata = const {},
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/events/',
        data: {
          'event_type': eventType,
          'message': message.trim(),
          'metadata': metadata,
        },
      );
      return RobotEvent.fromJson(res.data ?? const {});
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<ClearResult> purgeEvents(
    String deviceId, {
    String? eventType,
    DateTime? before,
  }) async {
    try {
      final params = <String, dynamic>{};
      if (eventType != null && eventType.isNotEmpty) {
        params['event_type'] = eventType;
      }
      if (before != null) {
        params['before'] = before.toUtc().toIso8601String();
      }
      final res = await _dio.delete<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/events/clear/',
        queryParameters: params,
      );
      return ClearResult.fromJson(res.data ?? const {});
    } catch (e) {
      throw mapDioError(e);
    }
  }
}

final commandsRepositoryProvider = Provider<CommandsRepository>((ref) {
  return HttpCommandsRepository(ref.watch(dioProvider));
});

final eventsRepositoryProvider = Provider<EventsRepository>((ref) {
  return HttpEventsRepository(ref.watch(dioProvider));
});
