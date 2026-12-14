import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pa2/core/theme/app_theme.dart';
import 'package:pa2/features/feed/models/post_model.dart';
import 'package:pa2/features/feed/services/feed_service.dart';
import 'package:pa2/features/feed/widgets/post_details_modal.dart';
import 'package:pa2/features/chat/screens/chat_screen.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';

class NotificationsModal extends StatefulWidget {
  const NotificationsModal({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NotificationsModal(),
    );
  }

  @override
  State<NotificationsModal> createState() => _NotificationsModalState();
}

class _NotificationsModalState extends State<NotificationsModal> {
  final _notifService = NotificationService();
  final _feedService = FeedService();

  @override
  void initState() {
    super.initState();
    _notifService.addListener(_onChanged);
  }

  @override
  void dispose() {
    _notifService.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  String _formatTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'Agora mesmo';
    if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'há ${diff.inHours}h';
    return '${time.day.toString().padLeft(2, '0')}/${time.month.toString().padLeft(2, '0')}';
  }

  Future<void> _handleNotificationTap(NotificationModel notif) async {
    _notifService.markAsRead(notif.id);

    if (notif.type == 'chat' && notif.vendorId != null) {
      Navigator.pop(context);
      final senderName = notif.title.replaceFirst('💬 Mensagem de ', '').replaceFirst('💬 Nova mensagem de ', '');
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            otherUserId: notif.vendorId!,
            otherUserName: senderName.isNotEmpty ? senderName : 'Conversa',
          ),
        ),
      );
      return;
    }

    if (notif.postId != null) {
      PostModel? post = _feedService.posts.where((p) => p.id == notif.postId).firstOrNull;

      // 1. Se não achou pelo ID exato, tenta casar pelo título ou conteúdo citado na notificação
      if (post == null && _feedService.posts.isNotEmpty) {
        post = _feedService.posts.where((p) {
          final titleLower = p.title.toLowerCase();
          return notif.message.toLowerCase().contains(titleLower) ||
              notif.title.toLowerCase().contains(titleLower);
        }).firstOrNull;
      }

      // 2. Se não achou na memória, busca diretamente no Supabase por id
      if (post == null) {
        try {
          final client = Supabase.instance.client;
          final row = await client
              .from('posts')
              .select('*, likes(user_id), comments(id)')
              .eq('id', notif.postId!)
              .maybeSingle();
          if (row != null) {
            final likes = row['likes'] as List<dynamic>? ?? [];
            final comments = row['comments'] as List<dynamic>? ?? [];
            final currentUserId = client.auth.currentUser?.id;
            post = PostModel(
              id: row['id'].toString(),
              vendorId: row['vendor_id'].toString(),
              vendorName: row['vendor_name'] ?? 'Vendedor(a)',
              vendorTradeName: row['vendor_trade_name'] ?? 'Ponto Local',
              vendorPhone: row['vendor_phone'],
              vendorReferencePoint: row['vendor_reference_point'],
              vendorPixKey: row['vendor_pix_key'],
              title: row['title'] ?? '',
              description: row['description'] ?? '',
              price: (row['price'] as num).toDouble(),
              imageUrl: row['image_url'],
              category: row['category'],
              createdAt: DateTime.tryParse(row['created_at'] ?? '') ?? DateTime.now(),
              likesCount: likes.length,
              commentsCount: comments.length,
              isLikedByMe: currentUserId != null ? likes.any((l) => l['user_id'] == currentUserId) : false,
            );
          }
        } catch (_) {}
      }

      // 3. Fallback inteligente: se for notificação de demonstração e o id não existir no banco, abre o primeiro lanche disponível no feed
      post ??= _feedService.posts.firstOrNull;

      if (post != null && mounted) {
        Navigator.pop(context); // fecha modal de notificações
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => PostDetailsModal(post: post!),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Este produto não está mais disponível no feed.'),
            backgroundColor: Colors.grey,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final notifications = _notifService.notifications;
    final unreadCount = _notifService.unreadCount;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppTheme.primaryLight,
                  child: const Icon(Icons.notifications_active, color: AppTheme.primaryDark),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          const Text(
                            'Notificações',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          if (unreadCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '$unreadCount nova${unreadCount > 1 ? 's' : ''}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const Text(
                        'Novidades e anúncios de ambulantes locais',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (unreadCount > 0)
                  TextButton.icon(
                    icon: const Icon(Icons.done_all, size: 16),
                    label: const Text('Ler todas', style: TextStyle(fontSize: 12)),
                    onPressed: () => _notifService.markAllAsRead(),
                  ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Lista de notificações
          Expanded(
            child: notifications.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.notifications_off_outlined, size: 64, color: Colors.grey.shade400),
                          const SizedBox(height: 16),
                          const Text(
                            'Nenhuma notificação por enquanto.',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Quando os ambulantes da sua região publicarem lanches frescos, você será avisado aqui!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: notifications.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, indent: 68),
                    itemBuilder: (context, index) {
                      final notif = notifications[index];
                      final isUnread = !notif.isRead;

                      return ListTile(
                        onTap: () => _handleNotificationTap(notif),
                        tileColor: isUnread ? AppTheme.primaryLight.withValues(alpha: 0.15) : null,
                        leading: Stack(
                          children: [
                            CircleAvatar(
                              backgroundColor: notif.type == 'new_post'
                                  ? Colors.orange.shade100
                                  : notif.type == 'chat'
                                      ? Colors.green.shade100
                                      : Colors.blue.shade100,
                              child: Icon(
                                notif.type == 'new_post'
                                    ? Icons.campaign
                                    : notif.type == 'chat'
                                        ? Icons.chat_bubble
                                        : Icons.info_outline,
                                color: notif.type == 'new_post'
                                    ? Colors.orange.shade900
                                    : notif.type == 'chat'
                                        ? Colors.green.shade900
                                        : Colors.blue.shade900,
                              ),
                            ),
                            if (isUnread)
                              Positioned(
                                right: 0,
                                top: 0,
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: const BoxDecoration(
                                    color: AppTheme.primaryColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        title: Text(
                          notif.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              notif.message,
                              style: TextStyle(
                                fontSize: 13,
                                color: isUnread ? AppTheme.textPrimary : AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text(
                                  _formatTime(notif.createdAt),
                                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                                ),
                                if (notif.postId != null) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade50,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: Colors.orange.shade200),
                                    ),
                                    child: Text(
                                      'Ver produto ➔',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                                if (notif.type == 'chat' && notif.vendorId != null) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: Colors.green.shade200),
                                    ),
                                    child: Text(
                                      'Abrir conversa ➔',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
