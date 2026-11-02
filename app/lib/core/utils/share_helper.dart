import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pa2/core/theme/app_theme.dart';
import 'package:pa2/features/feed/models/post_model.dart';
import 'package:pa2/features/auth/models/user_model.dart';

class ShareHelper {
  static const String baseUrl = 'https://achananrua.app';
  /// Link para baixar o aplicativo
  static const String appDownloadUrl = 'https://achananrua.app/download';

  /// Gera a URL direta para uma postagem
  static String getPostLink(String postId) => '$baseUrl/post/$postId';

  /// Gera a URL direta para o perfil de um vendedor
  static String getVendorLink(String vendorId) => '$baseUrl/vendor/$vendorId';

  /// Gera o texto formatado para compartilhamento de uma postagem
  static String formatPostMessage(PostModel post) {
    final buffer = StringBuffer();
    buffer.writeln('🍔 *Olha que delícia no AchaNaRua!*');
    buffer.writeln('🍴 *${post.title}* - R\$ ${post.price.toStringAsFixed(2)}');
    if (post.description.isNotEmpty) {
      buffer.writeln('📝 ${post.description}');
    }
    buffer.writeln('🏪 Vendedor: *${post.vendorTradeName}*');
    if (post.vendorReferencePoint != null && post.vendorReferencePoint!.isNotEmpty) {
      buffer.writeln('📍 Ponto: ${post.vendorReferencePoint}');
    }
    buffer.writeln('');
    buffer.writeln('📲 *Baixe o AchaNaRua:* $appDownloadUrl');
    buffer.writeln('👉 *Veja no AchaNaRua:* ${getPostLink(post.id)}');
    return buffer.toString();
  }

  /// Gera o texto formatado para compartilhamento de um perfil de vendedor
  static String formatVendorMessage(UserModel vendor) {
    final buffer = StringBuffer();
    final name = vendor.tradeName?.isNotEmpty == true ? vendor.tradeName! : vendor.name;
    buffer.writeln('🏪 *Conheça no AchaNaRua: $name*');
    if (vendor.bio != null && vendor.bio!.isNotEmpty) {
      buffer.writeln('✨ ${vendor.bio}');
    }
    if (vendor.referencePoint != null && vendor.referencePoint!.isNotEmpty) {
      buffer.writeln('📍 Ponto de Atendimento: ${vendor.referencePoint}');
    }
    if (vendor.phone != null && vendor.phone!.isNotEmpty) {
      buffer.writeln('📞 Contato: ${vendor.phone}');
    }
    buffer.writeln('');
    buffer.writeln('📲 *Baixe o AchaNaRua:* $appDownloadUrl');
    buffer.writeln('👉 *Veja no app:* ${getVendorLink(vendor.id)}');
    return buffer.toString();
  }

  /// Abre diretamente no aplicativo WhatsApp com o texto pré-preenchido
  static Future<bool> openWhatsApp(String text, {String? phone}) async {
    final cleanPhone = phone?.replaceAll(RegExp(r'[^0-9]'), '');
    final encoded = Uri.encodeComponent(text);
    
    // URI direta do app WhatsApp (nativa)
    final whatsappAppUri = (cleanPhone != null && cleanPhone.isNotEmpty)
        ? Uri.parse('whatsapp://send?phone=$cleanPhone&text=$encoded')
        : Uri.parse('whatsapp://send?text=$encoded');

    // URI web de contingência
    final webUri = (cleanPhone != null && cleanPhone.isNotEmpty)
        ? Uri.parse('https://api.whatsapp.com/send?phone=$cleanPhone&text=$encoded')
        : Uri.parse('https://api.whatsapp.com/send?text=$encoded');

    // 1. Tenta abrir diretamente no app nativo do WhatsApp instalado no aparelho
    try {
      final launched = await launchUrl(whatsappAppUri, mode: LaunchMode.externalApplication);
      if (launched) return true;
    } catch (_) {}

    // 2. Se não abrir nativo, tenta via web link oficial
    try {
      final launchedWeb = await launchUrl(webUri, mode: LaunchMode.externalApplication);
      if (launchedWeb) return true;
    } catch (_) {}

    // 3. Fallback final padrão da plataforma
    try {
      return await launchUrl(webUri, mode: LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }

  /// Exibe o Modal Completo de Compartilhamento de Postagem
  static void showSharePostModal(BuildContext context, PostModel post) {
    final shareText = formatPostMessage(post);
    final link = getPostLink(post.id);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ShareModal(
        title: 'Compartilhar Postagem',
        subtitle: post.title,
        link: link,
        fullText: shareText,
        icon: Icons.fastfood,
      ),
    );
  }

  /// Exibe o Modal Completo de Compartilhamento de Perfil de Vendedor
  static void showShareVendorModal(BuildContext context, UserModel vendor) {
    final shareText = formatVendorMessage(vendor);
    final link = getVendorLink(vendor.id);
    final tradeName = vendor.tradeName?.isNotEmpty == true ? vendor.tradeName! : vendor.name;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ShareModal(
        title: 'Compartilhar Perfil',
        subtitle: tradeName,
        link: link,
        fullText: shareText,
        icon: Icons.storefront,
      ),
    );
  }
}

class _ShareModal extends StatelessWidget {
  final String title;
  final String subtitle;
  final String link;
  final String fullText;
  final IconData icon;

  const _ShareModal({
    required this.title,
    required this.subtitle,
    required this.link,
    required this.fullText,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppTheme.primaryLight,
                child: Icon(icon, color: AppTheme.primaryDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),

          // Link Box do Item
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              children: [
                const Icon(Icons.link, size: 20, color: Colors.grey),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Link do Item:', style: TextStyle(fontSize: 10, color: AppTheme.textSecondary, fontWeight: FontWeight.bold)),
                      Text(
                        link,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy, size: 18, color: AppTheme.primaryColor),
                  tooltip: 'Copiar link do item',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: link));
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Row(
                          children: [
                            Icon(Icons.check_circle, color: Colors.white, size: 18),
                            SizedBox(width: 8),
                            Text('Link copiado para a área de transferência!'),
                          ],
                        ),
                        backgroundColor: Colors.green,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Link para Baixar o Aplicativo
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade300),
            ),
            child: Row(
              children: [
                Icon(Icons.download_for_offline, size: 20, color: Colors.amber.shade900),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Link para Baixar o App:',
                        style: TextStyle(fontSize: 10, color: Colors.amber.shade900, fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        ShareHelper.appDownloadUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.copy, size: 18, color: Colors.amber.shade900),
                  tooltip: 'Copiar link de download do app',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () {
                    Clipboard.setData(const ClipboardData(text: ShareHelper.appDownloadUrl));
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Row(
                          children: [
                            Icon(Icons.check_circle, color: Colors.white, size: 18),
                            SizedBox(width: 8),
                            Text('Link para baixar o app copiado!'),
                          ],
                        ),
                        backgroundColor: Colors.green,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Action Buttons
          Row(
            children: [
              // WhatsApp
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.chat, size: 20),
                  label: const Text('WhatsApp'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  onPressed: () async {
                    Navigator.pop(context);
                    final success = await ShareHelper.openWhatsApp(fullText);
                    if (!success && context.mounted) {
                      Clipboard.setData(ClipboardData(text: fullText));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('WhatsApp não encontrado. Texto copiado para a área de transferência!'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                    }
                  },
                ),
              ),

              const SizedBox(width: 12),

              // Copiar Texto Completo
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.copy_all, size: 20),
                  label: const Text('Copiar Texto'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryColor,
                    minimumSize: const Size(0, 48),
                    side: const BorderSide(color: AppTheme.primaryColor),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: fullText));
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Row(
                          children: [
                            Icon(Icons.check_circle, color: Colors.white, size: 18),
                            SizedBox(width: 8),
                            Text('Texto completo copiado com sucesso!'),
                          ],
                        ),
                        backgroundColor: Colors.green,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
