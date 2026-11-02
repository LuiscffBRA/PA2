import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/notification_model.dart';
import '../widgets/in_app_notification_banner.dart';
import 'package:pa2/features/auth/services/auth_service.dart';

class NotificationService extends ChangeNotifier {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  NotificationService._internal() {
    _initSeedNotifications();
    _fetchFromSupabase();
  }

  final List<NotificationModel> _notifications = [];

  List<NotificationModel> get notifications => List.unmodifiable(_notifications);

  int get unreadCount => _notifications.where((n) => !n.isRead).length;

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

    // Exibe banner animado no topo da tela estilo notificação nativa
    try {
      InAppNotificationBanner.show(notif);
    } catch (_) {}

    try {
      final client = Supabase.instance.client;
      await client.from('notifications').insert(notif.toJson());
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
        Supabase.instance.client
            .from('notifications')
            .update({'is_read': true})
            .match({'is_read': false});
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
