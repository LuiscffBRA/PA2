import 'package:flutter/material.dart';
import 'package:pa2/core/theme/app_theme.dart';
import '../models/notification_model.dart';
import 'package:pa2/main.dart';
import 'package:pa2/features/chat/screens/chat_screen.dart';
import 'package:pa2/features/auth/services/auth_service.dart';
import 'notifications_modal.dart';

class InAppNotificationBanner {
  static OverlayEntry? _currentEntry;

  /// Exibe um banner animado no topo da tela estilo Notificação do Sistema
  static void show(NotificationModel notif) {
    try {
      final overlay = navigatorKey.currentState?.overlay;
      if (overlay == null) return;

      // Remove banner anterior se ainda estiver na tela
      _currentEntry?.remove();
      _currentEntry = null;

      late OverlayEntry entry;
      entry = OverlayEntry(
        builder: (context) => _BannerWidget(
          notification: notif,
          onDismiss: () {
            if (_currentEntry == entry) {
              entry.remove();
              _currentEntry = null;
            }
          },
          onTap: () {
            if (_currentEntry == entry) {
              entry.remove();
              _currentEntry = null;
            }
            _handleNotificationClick(notif);
          },
        ),
      );

      _currentEntry = entry;
      overlay.insert(entry);
    } catch (e) {
      debugPrint('Aviso ao exibir banner de notificação: $e');
    }
  }

  static void _handleNotificationClick(NotificationModel notif) {
    final context = navigatorKey.currentContext;
    if (context == null) return;

    if (notif.type == 'chat' && notif.vendorId != null) {
      final myId = AuthService().currentUser?.id;
      if (myId != null && notif.vendorId == myId) {
        NotificationsModal.show(context);
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            otherUserId: notif.vendorId!,
            otherUserName: notif.title.replaceFirst('💬 Mensagem de ', ''),
          ),
        ),
      );
    } else {
      NotificationsModal.show(context);
    }
  }
}

class _BannerWidget extends StatefulWidget {
  final NotificationModel notification;
  final VoidCallback onDismiss;
  final VoidCallback onTap;

  const _BannerWidget({
    required this.notification,
    required this.onDismiss,
    required this.onTap,
  });

  @override
  State<_BannerWidget> createState() => _BannerWidgetState();
}

class _BannerWidgetState extends State<_BannerWidget> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _offsetAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 350),
      reverseDuration: const Duration(milliseconds: 250),
      vsync: this,
    );

    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0.0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeIn,
    ));

    _controller.forward();

    // Auto-dismiss após 4.5 segundos
    Future.delayed(const Duration(milliseconds: 4500), () {
      if (mounted) {
        _controller.reverse().then((_) {
          widget.onDismiss();
        });
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isChat = widget.notification.type == 'chat';
    final topPadding = MediaQuery.of(context).padding.top;

    return Positioned(
      top: topPadding + 8,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: SlideTransition(
          position: _offsetAnimation,
          child: GestureDetector(
            onTap: widget.onTap,
            onVerticalDragUpdate: (details) {
              if (details.primaryDelta != null && details.primaryDelta! < -4) {
                _controller.reverse().then((_) => widget.onDismiss());
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF222831),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
                border: Border.all(
                  color: isChat ? AppTheme.primaryColor : AppTheme.secondaryColor,
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (isChat ? AppTheme.primaryColor : AppTheme.secondaryColor).withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isChat ? Icons.chat_bubble : Icons.fastfood,
                      color: isChat ? AppTheme.primaryLight : AppTheme.secondaryColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.notification.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.notification.message,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 12,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.arrow_forward_ios,
                    color: Colors.white.withOpacity(0.4),
                    size: 14,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
