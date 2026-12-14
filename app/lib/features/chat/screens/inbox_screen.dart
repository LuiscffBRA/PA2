import 'package:flutter/material.dart';
import 'package:pa2/core/theme/app_theme.dart';
import 'package:pa2/features/auth/services/auth_service.dart';
import 'package:pa2/features/chat/screens/chat_screen.dart';
import 'package:pa2/features/chat/services/chat_service.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final _chatService = ChatService();
  String _currentUserId = '';
  final Map<String, String> _userNamesCache = {};

  @override
  void initState() {
    super.initState();
    _currentUserId = AuthService().currentUser?.id ?? '';
    ChatService.saveLastInboxOpenTime(_currentUserId);
  }

  Future<void> _fetchUserName(String userId) async {
    if (_userNamesCache.containsKey(userId)) return;
    try {
      final prof = await AuthService().getUserProfile(userId);
      if (prof != null) {
        final name = prof.tradeName?.isNotEmpty == true
            ? prof.tradeName!
            : (prof.name.isNotEmpty ? prof.name : 'Usuário');
        if (mounted) {
          setState(() {
            _userNamesCache[userId] = name;
          });
        }
      }
    } catch (_) {}
  }

  String _formatTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    final now = DateTime.now();
    final isToday = local.year == now.year && local.month == now.month && local.day == now.day;
    if (isToday) {
      return "${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}";
    }
    return "${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUserId.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Minhas Conversas'),
          backgroundColor: AppTheme.primaryColor,
        ),
        body: const Center(
          child: Text('Você precisa estar logado para ver suas conversas.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Minhas Conversas'),
        backgroundColor: AppTheme.primaryColor,
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _chatService.getInboxStream(_currentUserId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Erro ao carregar conversas: ${snapshot.error}'));
          }

          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Center(
              child: Text(
                'Nenhuma conversa encontrada.',
                style: TextStyle(color: Colors.grey, fontSize: 16),
              ),
            );
          }

          // Agrupa as conversas calculando a última mensagem e a quantidade de não lidas
          final Map<String, Map<String, dynamic>> grouped = {};

          for (final row in rows) {
            final senderId = row['sender_id']?.toString() ?? '';
            final receiverId = row['receiver_id']?.toString() ?? '';
            final isMeSender = senderId == _currentUserId;
            final otherUserId = isMeSender ? receiverId : senderId;

            if (otherUserId.isEmpty || otherUserId == _currentUserId) continue;

            final isRead = row['is_read'] as bool? ?? false;
            final content = row['content']?.toString() ?? '';
            final createdAt = DateTime.tryParse(row['created_at']?.toString() ?? '') ?? DateTime.now();

            if (!grouped.containsKey(otherUserId)) {
              grouped[otherUserId] = {
                'otherUserId': otherUserId,
                'lastMessage': content,
                'createdAt': createdAt,
                'lastMessageIsMe': isMeSender,
                'lastMessageIsRead': isRead,
                'unreadCount': (!isMeSender && !isRead) ? 1 : 0,
              };

              // Carrega o nome do usuário em background caso ainda não esteja em cache
              if (!_userNamesCache.containsKey(otherUserId)) {
                _fetchUserName(otherUserId);
              }
            } else {
              // Mensagens anteriores do mesmo contato
              if (!isMeSender && !isRead) {
                grouped[otherUserId]!['unreadCount'] = (grouped[otherUserId]!['unreadCount'] as int) + 1;
              }
            }
          }

          final conversations = grouped.values.toList();
          if (conversations.isEmpty) {
            return const Center(
              child: Text(
                'Nenhuma conversa encontrada.',
                style: TextStyle(color: Colors.grey, fontSize: 16),
              ),
            );
          }

          return ListView.separated(
            itemCount: conversations.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final chat = conversations[index];
              final otherUserId = chat['otherUserId'] as String;
              final otherUserName = _userNamesCache[otherUserId] ?? 'Conversa';
              final int unreadCount = chat['unreadCount'] as int;
              final bool hasUnread = unreadCount > 0;
              final bool isMeSender = chat['lastMessageIsMe'] as bool;
              final bool isRead = chat['lastMessageIsRead'] as bool;
              final DateTime createdAt = chat['createdAt'] as DateTime;

              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: CircleAvatar(
                  radius: 24,
                  backgroundColor: AppTheme.primaryLight,
                  child: Text(
                    otherUserName.isNotEmpty ? otherUserName[0].toUpperCase() : 'U',
                    style: const TextStyle(
                      color: AppTheme.primaryDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
                title: Text(
                  otherUserName,
                  style: TextStyle(
                    fontWeight: hasUnread ? FontWeight.bold : FontWeight.w600,
                    fontSize: 16,
                    color: AppTheme.textPrimary,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      if (isMeSender) ...[
                        Icon(
                          Icons.done_all,
                          size: 16,
                          color: isRead ? Colors.blue : Colors.grey.shade400,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          chat['lastMessage'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: hasUnread ? FontWeight.w600 : FontWeight.normal,
                            color: hasUnread ? AppTheme.textPrimary : Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _formatTime(createdAt),
                      style: TextStyle(
                        fontSize: 12,
                        color: hasUnread ? AppTheme.secondaryColor : Colors.grey.shade500,
                        fontWeight: hasUnread ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (hasUnread)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.secondaryColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 18),
                  ],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        otherUserId: otherUserId,
                        otherUserName: otherUserName,
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
