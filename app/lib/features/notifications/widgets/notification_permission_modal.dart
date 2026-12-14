import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pa2/core/theme/app_theme.dart';
import '../services/fcm_service.dart';

class NotificationPermissionModal extends StatelessWidget {
  static const String _prefKey = 'has_asked_notification_permission';
  static const String _enabledKey = 'notifications_system_enabled';

  const NotificationPermissionModal({super.key});

  /// Verifica se a permissão já foi solicitada e exibe o modal caso seja a primeira vez
  static Future<void> checkAndShow(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final alreadyAsked = prefs.getBool(_prefKey) ?? false;
      if (!alreadyAsked && context.mounted) {
        // Aguarda uma fração de segundo para a tela inicial renderizar suavemente
        await Future.delayed(const Duration(milliseconds: 600));
        if (!context.mounted) return;

        await showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          isDismissible: false,
          enableDrag: false,
          backgroundColor: Colors.transparent,
          builder: (_) => const NotificationPermissionModal(),
        );
      }
    } catch (_) {}
  }

  /// Retorna se o usuário autorizou as notificações
  static Future<bool> isNotificationsEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_enabledKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> _handleResponse(BuildContext context, bool accepted) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, true);
      await prefs.setBool(_enabledKey, accepted);
    } catch (_) {}

    if (accepted) {
      await FcmService().requestPermissionAndSyncToken();
    }

    if (context.mounted) {
      Navigator.pop(context);
      if (accepted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.notifications_active, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('Notificações ativadas com sucesso!'),
              ],
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 44,
            height: 4,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Ícone em destaque
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_active_outlined,
              size: 48,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: 18),

          // Título
          const Text(
            'Deseja receber notificações?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),

          // Descrição clara focada na regra do usuário
          const Text(
            'Fique por dentro das novidades! Receba avisos no celular sempre que os vendedores ambulantes que você segue anunciarem lanches frescos ou novas promoções na sua vizinhança.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),

          // Botão Ativar
          ElevatedButton.icon(
            icon: const Icon(Icons.check_circle_outline, size: 20),
            label: const Text(
              'Permitir Notificações',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 2,
            ),
            onPressed: () => _handleResponse(context, true),
          ),
          const SizedBox(height: 10),

          // Botão Agora Não
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.grey.shade600,
              minimumSize: const Size(double.infinity, 42),
            ),
            onPressed: () => _handleResponse(context, false),
            child: const Text('Agora não', style: TextStyle(fontSize: 15)),
          ),
        ],
        ),
      ),
    );
  }
}
