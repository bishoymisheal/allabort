import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_message.dart';
import '../models/paginated_response.dart';
import 'api_client.dart';

/// Repository contract for FE2 (AI Voice Chat & Audio) REST endpoints.
abstract class ChatRepository {
  Future<PaginatedResponse<ChatMessage>> listMessages(
    String deviceId, {
    String? sender,
    int page = 1,
    int pageSize = 20,
  });

  Future<ChatInteractionResponse> sendMessage(
    String deviceId, {
    required String text,
    String sender = ChatSenders.user,
    String? voice,
  });

  Future<ClearResult> clearMessages(String deviceId);
}

class HttpChatRepository implements ChatRepository {
  HttpChatRepository(this._dio);

  final Dio _dio;

  @override
  Future<PaginatedResponse<ChatMessage>> listMessages(
    String deviceId, {
    String? sender,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final params = <String, dynamic>{
        'page': page,
        'page_size': pageSize,
      };
      if (sender != null && sender.isNotEmpty) {
        params['sender'] = sender;
      }
      final res = await _dio.get<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/messages/',
        queryParameters: params,
      );
      return PaginatedResponse.fromJson(
        res.data ?? const {},
        ChatMessage.fromJson,
      );
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<ChatInteractionResponse> sendMessage(
    String deviceId, {
    required String text,
    String sender = ChatSenders.user,
    String? voice,
  }) async {
    try {
      final body = <String, dynamic>{
        'text': text.trim(),
        'sender': sender,
      };
      if (voice != null && voice.trim().isNotEmpty) {
        body['voice'] = voice.trim();
      }
      final res = await _dio.post<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/messages/',
        data: body,
        options: Options(
          receiveTimeout: const Duration(seconds: 35),
        ),
      );
      return ChatInteractionResponse.fromJson(res.data ?? const {});
    } catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<ClearResult> clearMessages(String deviceId) async {
    try {
      final res = await _dio.delete<Map<String, dynamic>>(
        '/api/v1/devices/$deviceId/messages/clear/',
      );
      return ClearResult.fromJson(res.data ?? const {});
    } catch (e) {
      throw mapDioError(e);
    }
  }
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return HttpChatRepository(ref.watch(dioProvider));
});
