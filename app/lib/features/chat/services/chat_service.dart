import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pa2/features/chat/models/chat_message_model.dart';
import 'package:pa2/features/notifications/services/notification_service.dart';

import 'package:shared_preferences/shared_preferences.dart';

class ChatService {
  static String _lastOpenKey(String userId) => 'last_inbox_open_time_$userId';
  
  // Inicializa com o momento atual para não tratar histórico antigo como não lido em primeira abertura
  static DateTime lastInboxOpenTime = DateTime.now();

  static Future<void> loadLastInboxOpenTime([String? userId]) async {
    final uid = userId ?? Supabase.instance.client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final timeStr = prefs.getString(_lastOpenKey(uid));
      if (timeStr != null) {
        lastInboxOpenTime = DateTime.parse(timeStr);
      } else {
        lastInboxOpenTime = DateTime.now();
        await prefs.setString(_lastOpenKey(uid), lastInboxOpenTime.toIso8601String());
      }
    } catch (e) {
      debugPrint('Erro ao carregar lastInboxOpenTime: $e');
    }
  }

  static Future<void> saveLastInboxOpenTime([dynamic arg1, DateTime? arg2]) async {
    String? uid;
    DateTime now = DateTime.now();

    if (arg1 is String) {
      uid = arg1;
      if (arg2 != null) now = arg2;
    } else if (arg1 is DateTime) {
      now = arg1;
    }

    lastInboxOpenTime = now;
    uid ??= Supabase.instance.client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastOpenKey(uid), now.toIso8601String());
    } catch (e) {
      debugPrint('Erro ao salvar lastInboxOpenTime: $e');
    }
  }
  
  SupabaseClient get _client => Supabase.instance.client;

  /// Retorna o fluxo em tempo real de mensagens entre o usuário logado e outro usuário
  Stream<List<ChatMessageModel>> getMessagesStream(String currentUserId, String otherUserId) {
    return _client
        .from('chat_messages')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: true)
        .map((maps) {
      // Filtra localmente porque o .stream() do Supabase com OR ainda pode ter limitações complexas
      // Mas as políticas de RLS garantem que só vem mensagens minhas (enviadas ou recebidas)
      return maps
          .where((row) =>
              (row['sender_id'] == currentUserId && row['receiver_id'] == otherUserId) ||
              (row['sender_id'] == otherUserId && row['receiver_id'] == currentUserId))
          .map((row) => ChatMessageModel.fromJson(row))
          .toList();
    });
  }

  /// Marca como lidas todas as mensagens recebidas de um determinado usuário
  Future<void> markMessagesAsRead(String currentUserId, String otherUserId) async {
    if (currentUserId.isEmpty || otherUserId.isEmpty) return;
    try {
      await _client
          .from('chat_messages')
          .update({'is_read': true})
          .eq('receiver_id', currentUserId)
          .eq('sender_id', otherUserId)
          .eq('is_read', false);
    } catch (e) {
      // Se a coluna is_read ainda não foi adicionada no Supabase ou falhou, registra aviso amigável
      debugPrint('Aviso ao marcar mensagens como lidas (verifique coluna is_read no Supabase): $e');
    }
  }

  /// Retorna o fluxo em tempo real de todas as mensagens do usuário atual para a caixa de entrada
  Stream<List<Map<String, dynamic>>> getInboxStream(String currentUserId) {
    return _client
        .from('chat_messages')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .map((maps) => maps.where((row) =>
            row['sender_id'] == currentUserId || row['receiver_id'] == currentUserId
        ).toList());
  }

  /// Envia uma nova mensagem (Onda 5 - Notificação de chat)
  Future<void> sendMessage(
    String senderId,
    String receiverId,
    String content, {
    String? senderName,
  }) async {
    if (content.trim().isEmpty) return;
    
    try {
      await _client.from('chat_messages').insert({
        'sender_id': senderId,
        'receiver_id': receiverId,
        'content': content.trim(),
        'is_read': false,
      });
    } catch (e) {
      // Tenta fallback sem is_read se o banco não tiver a coluna ainda
      try {
        await _client.from('chat_messages').insert({
          'sender_id': senderId,
          'receiver_id': receiverId,
          'content': content.trim(),
        });
      } catch (err) {
        debugPrint('Aviso Supabase (Chat offline/teste): $err');
      }
    }

    // Dispara notificação de chat para o destinatário (Onda 5)
    try {
      NotificationService().notifyChatMessage(
        senderId: senderId,
        receiverId: receiverId,
        senderName: senderName ?? 'Usuário',
        messageContent: content.trim(),
      );
    } catch (_) {}
  }
}
