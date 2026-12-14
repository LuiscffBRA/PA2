import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/notification_model.dart';
import '../widgets/in_app_notification_banner.dart';
import '../widgets/notification_permission_modal.dart';
import 'package:pa2/features/auth/services/auth_service.dart';

class NotificationService extends ChangeNotifier {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  NotificationService._internal() {
    _initSeedNotifications();
    refresh();
  }

  final List<NotificationModel> _notifications = [];
  StreamSubscription<List<Map<String, dynamic>>>? _chatSub;
  StreamSubscription<List<Map<String, dynamic>>>? _postsSub;
  String? _listeningUserId;
  bool _chatSeeded = false;
  bool _postsSeeded = false;
  final Set<String> _knownChatIds = {};
  final Set<String> _knownPostIds = {};

  List<NotificationModel> get notifications => List.unmodifiable(_notifications);

  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  /// Atualiza notificações do usuário logado e inicia listeners Realtime
  Future<void> refresh() async {
    await _fetchFromSupabase();
    startRealtimeListeners();
  }

  /// Inicia listeners em tempo real no Supabase para mensagens recebidas e novos anúncios
  void startRealtimeListeners() {
    try {
      final client = Supabase.instance.client;
      final currentUserId = client.auth.currentUser?.id;
      if (currentUserId == null || currentUserId.isEmpty) return;
      if (_listeningUserId == currentUserId && _chatSub != null && _postsSub != null) {
        return;
      }

      _stopRealtimeListeners();
      _listeningUserId = currentUserId;
      _chatSeeded = false;
      _postsSeeded = false;
      _knownChatIds.clear();
      _knownPostIds.clear();

      // 1. Escuta mensagens de chat recebidas por este usuário
      _chatSub = client
          .from('chat_messages')
          .stream(primaryKey: ['id'])
          .eq('receiver_id', currentUserId)
          .listen((rows) async {
        if (!_chatSeeded) {
          for (final row in rows) {
            final id = row['id']?.toString();
            if (id != null) _knownChatIds.add(id);
          }
          _chatSeeded = true;
          return;
        }

        for (final row in rows) {
          final id = row['id']?.toString();
          if (id == null || _knownChatIds.contains(id)) continue;
          _knownChatIds.add(id);

          final senderId = row['sender_id']?.toString() ?? '';
          if (senderId.isEmpty || senderId == currentUserId) continue;

          final content = row['content']?.toString() ?? '';
          String senderName = 'Novo contato';
          try {
            final profile = await client
                .from('profiles')
                .select('name, trade_name')
                .eq('id', senderId)
                .maybeSingle();
            if (profile != null) {
              final trade = profile['trade_name']?.toString();
              final name = profile['name']?.toString();
              senderName = (trade != null && trade.isNotEmpty)
                  ? trade
                  : (name != null && name.isNotEmpty ? name : senderName);
            }
          } catch (_) {}

          await notifyChatMessage(
            senderId: senderId,
            receiverId: currentUserId,
            senderName: senderName,
            messageContent: content,
          );
        }
      }, onError: (e) {
        debugPrint('Aviso Realtime (Chat Notificações): $e');
      });

      // 2. Escuta novos anúncios publicados por outros vendedores
      _postsSub = client
          .from('posts')
          .stream(primaryKey: ['id'])
          .order('created_at', ascending: false)
          .limit(20)
          .listen((rows) async {
        if (!_postsSeeded) {
          for (final row in rows) {
            final id = row['id']?.toString();
            if (id != null) _knownPostIds.add(id);
          }
          _postsSeeded = true;
          return;
        }

        for (final row in rows) {
          final id = row['id']?.toString();
          if (id == null || _knownPostIds.contains(id)) continue;
          _knownPostIds.add(id);

          final vendorId = row['vendor_id']?.toString() ?? '';
          if (vendorId.isEmpty || vendorId == currentUserId) continue;

          final vendorTradeName = (row['vendor_trade_name']?.toString().isNotEmpty == true)
              ? row['vendor_trade_name'].toString()
              : (row['vendor_name']?.toString() ?? 'Vendedor Local');
          final postTitle = row['title']?.toString() ?? 'Novo produto';
          final price = (row['price'] as num?)?.toDouble() ?? 0.0;

          await notifyNewPost(
            vendorTradeName: vendorTradeName,
            postTitle: postTitle,
            price: price,
            postId: id,
            vendorId: vendorId,
          );
        }
      }, onError: (e) {
        debugPrint('Aviso Realtime (Posts Notificações): $e');
      });
    } catch (e) {
      debugPrint('Aviso Realtime (Notificações offline/teste): $e');
    }
  }

  void _stopRealtimeListeners() {
    _chatSub?.cancel();
    _chatSub = null;
    _postsSub?.cancel();
    _postsSub = null;
    _listeningUserId = null;
  }

  void _initSeedNotifications() {
    if (_notifications.isNotEmpty) return;
    _notifications.addAll([
      NotificationModel(
        id: 'notif_1',
        title: '🎉 Novo anúncio no AchaNaRua!',
        message: 'Kátia da Esquina acabou de postar: Pastel de Carne com Queijo na Hora!',
        type: 'new_post',
        postId: 'post_1',
        vendorId: 'v_1',
        createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
        isRead: false,
      ),
      NotificationModel(
        id: 'notif_2',
        title: '🔥 Oferta fresquinha na vizinhança!',
        message: 'Ponto do Renato - Tapiocas postou: Tapioca Nordestina Tradicional.',
        type: 'new_post',
        postId: 'post_19',
        vendorId: 'v_2',
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
        isRead: false,
      ),
      NotificationModel(
        id: 'notif_3',
        title: '👋 Bem-vindo ao AchaNaRua!',
        message: 'Descubra os melhores lanches e comerciantes da sua rua agora mesmo.',
        type: 'system',
        createdAt: DateTime.now().subtract(const Duration(hours: 4)),
        isRead: true,
      ),
    ]);
  }

  Future<void> _fetchFromSupabase() async {
    try {
      final client = Supabase.instance.client;
      final currentUserId = client.auth.currentUser?.id;
      if (currentUserId == null) return;

      final response = await client
          .from('notifications')
          .select()
          .eq('user_id', currentUserId)
          .order('created_at', ascending: false);

      final dbNotifs = (response as List).map((row) => NotificationModel.fromJson(row)).toList();
      if (dbNotifs.isNotEmpty) {
        _notifications.clear();
        _notifications.addAll(dbNotifs);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Aviso Supabase (Notificações em fallback): $e');
    }
  }

  /// Adiciona uma nova notificação (por exemplo, quando um vendedor cria um post)
  Future<NotificationModel> addNotification({
    required String title,
    required String message,
    String type = 'new_post',
    String? postId,
    String? vendorId,
  }) async {
    final notif = NotificationModel(
      id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      message: message,
      type: type,
      postId: postId,
      vendorId: vendorId,
      createdAt: DateTime.now(),
      isRead: false,
    );

    _notifications.insert(0, notif);
    notifyListeners();

    // Exibe banner animado no topo da tela se o usuário permitiu notificações
    try {
      final enabled = await NotificationPermissionModal.isNotificationsEnabled();
      if (enabled) {
        InAppNotificationBanner.show(notif);
      }
    } catch (_) {}

    try {
      final client = Supabase.instance.client;
      final payload = notif.toJson();
      final currentUserId = client.auth.currentUser?.id;
      if (currentUserId != null) {
        payload['user_id'] = currentUserId;
      }
      await client.from('notifications').insert(payload);
    } catch (e) {
      debugPrint('Aviso Supabase: erro ao persistir notificação ($e)');
    }

    return notif;
  }

  /// Notifica sobre um novo anúncio publicado por um vendedor
  Future<NotificationModel> notifyNewPost({
    required String vendorTradeName,
    required String postTitle,
    required double price,
    required String postId,
    required String vendorId,
  }) async {
    final title = '📢 Novo Lanche: $vendorTradeName!';
    final message = 'Acabou de sair "$postTitle" por R\$ ${price.toStringAsFixed(2)}. Garanta o seu!';
    return addNotification(
      title: title,
      message: message,
      type: 'new_post',
      postId: postId,
      vendorId: vendorId,
    );
  }

  /// Notifica sobre uma nova mensagem de chat recebida (Onda 5 - Notificação de chat)
  Future<NotificationModel> notifyChatMessage({
    required String senderId,
    required String senderName,
    required String messageContent,
    String? receiverId,
  }) async {
    final currentUserId = AuthService().currentUser?.id;

    // Se o usuário atual for quem enviou a mensagem, NUNCA recebe notificação/banner de si mesmo
    final isSelfSent = currentUserId != null && currentUserId == senderId;
    if (isSelfSent) {
      return NotificationModel(
        id: 'chat_sent_${DateTime.now().millisecondsSinceEpoch}',
        title: '💬 Mensagem enviada',
        message: messageContent,
        type: 'chat',
        vendorId: receiverId ?? senderId,
      );
    }

    final title = '💬 Mensagem de $senderName';
    return addNotification(
      title: title,
      message: messageContent,
      type: 'chat',
      vendorId: senderId,
    );
  }

  /// Marca uma notificação como lida
  void markAsRead(String notifId) {
    final index = _notifications.indexWhere((n) => n.id == notifId);
    if (index != -1 && !_notifications[index].isRead) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
      notifyListeners();

      try {
        Supabase.instance.client
            .from('notifications')
            .update({'is_read': true})
            .eq('id', notifId);
      } catch (_) {}
    }
  }

  /// Marca todas as notificações como lidas
  void markAllAsRead() {
    bool hasUnread = false;
    for (int i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
        hasUnread = true;
      }
    }
    if (hasUnread) {
      notifyListeners();
      try {
        final client = Supabase.instance.client;
        final currentUserId = client.auth.currentUser?.id;
        if (currentUserId != null) {
          client
              .from('notifications')
              .update({'is_read': true})
              .match({'is_read': false, 'user_id': currentUserId});
        }
      } catch (_) {}
    }
  }

  /// Limpa todas as notificações
  void clearAll() {
    _notifications.clear();
    notifyListeners();
  }

  @visibleForTesting
  void reset() {
    _notifications.clear();
    _initSeedNotifications();
    notifyListeners();
  }
}
