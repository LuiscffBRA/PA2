import 'package:flutter_test/flutter_test.dart';
import 'package:pa2/features/auth/models/user_model.dart';
import 'package:pa2/features/feed/models/post_model.dart';
import 'package:pa2/features/feed/services/feed_service.dart';
import 'package:pa2/features/chat/services/chat_service.dart';
import 'package:pa2/features/notifications/services/notification_service.dart';
import 'package:pa2/features/profile/services/follow_service.dart';
import 'package:pa2/features/moderation/models/report_model.dart';
import 'package:pa2/features/moderation/services/moderation_service.dart';

void main() {
  group('Onda 5 — Gestão, Relacionamento & Segurança', () {
    late FeedService feedService;
    late NotificationService notifService;
    late FollowService followService;
    late ModerationService moderationService;

    setUp(() {
      feedService = FeedService();
      feedService.reset();

      notifService = NotificationService();
      notifService.reset();

      followService = FollowService();
      followService.reset();

      moderationService = ModerationService();
      moderationService.reset();
    });

    // =========================================================================
    // 1. DELETAR POSTAGEM
    // =========================================================================
    group('1. Deletar Postagem', () {
      test('Deve excluir uma postagem pelo autor com sucesso e remover do feed', () async {
        final initialPost = feedService.posts.firstWhere((p) => p.id == 'post_1');
        final initialCount = feedService.posts.length;

        // Comentários associados existem
        final commentsBefore = await feedService.fetchComments('post_1');
        expect(commentsBefore, isNotEmpty);

        await feedService.deletePost(
          postId: initialPost.id,
          vendorId: initialPost.vendorId,
        );

        expect(feedService.posts.length, equals(initialCount - 1));
        expect(feedService.posts.any((p) => p.id == 'post_1'), isFalse);

        // Comentários também são limpos
        final commentsAfter = await feedService.fetchComments('post_1');
        expect(commentsAfter, isEmpty);
      });

      test('Não deve permitir que outro usuário exclua a postagem de um vendedor', () async {
        final post = feedService.posts.firstWhere((p) => p.id == 'post_1');

        expect(
          () => feedService.deletePost(
            postId: post.id,
            vendorId: 'hacker_outro_usuario',
          ),
          throwsException,
        );
      });

      test('Deve lançar erro ao tentar excluir postagem inexistente', () async {
        expect(
          () => feedService.deletePost(
            postId: 'post_fantasma_9999',
            vendorId: 'v_1',
          ),
          throwsException,
        );
      });
    });

    // =========================================================================
    // 2. NOTIFICAÇÃO DE CHAT
    // =========================================================================
    group('2. Notificação de Chat', () {
      test('notifyChatMessage deve registrar notificação do tipo chat com nome do remetente', () async {
        final initialUnread = notifService.unreadCount;

        final notif = await notifService.notifyChatMessage(
          senderId: 'cli_josue',
          senderName: 'Josué Santos',
          messageContent: 'Boa tarde, ainda tem pastel de carne?',
        );

        expect(notif.type, equals('chat'));
        expect(notif.title, contains('Josué Santos'));
        expect(notif.message, equals('Boa tarde, ainda tem pastel de carne?'));
        expect(notif.vendorId, equals('cli_josue'));
        expect(notifService.unreadCount, equals(initialUnread + 1));
      });

      test('ChatService.sendMessage deve despachar notificação para o destinatário', () async {
        final chatService = ChatService();
        final initialNotifCount = notifService.notifications.length;

        await chatService.sendMessage(
          'user_sender_123',
          'user_receiver_456',
          'O lanche já está pronto para retirada?',
          senderName: 'Marta Ferreira',
        );

        expect(notifService.notifications.length, equals(initialNotifCount + 1));
        final latest = notifService.notifications.first;
        expect(latest.type, equals('chat'));
        expect(latest.title, contains('Marta Ferreira'));
        expect(latest.message, contains('pronto para retirada'));
      });
    });

    // =========================================================================
    // 3. SEGUIR / DEIXAR DE SEGUIR VENDEDOR
    // =========================================================================
    group('3. Seguir e Deixar de Seguir Vendedor', () {
      test('Deve iniciar com vendedor não seguido e contagem inicial correta', () {
        expect(followService.isFollowing('v_1'), isFalse);
        expect(followService.getFollowersCount('v_1'), equals(48));
      });

      test('Deve alternar de não-seguindo para seguindo e incrementar contador', () async {
        final initialCount = followService.getFollowersCount('v_1');

        final followed = await followService.toggleFollow(
          vendorId: 'v_1',
          followerId: 'client_teste',
          vendorTradeName: 'Kátia Salgados',
        );

        expect(followed, isTrue);
        expect(followService.isFollowing('v_1'), isTrue);
        expect(followService.getFollowersCount('v_1'), equals(initialCount + 1));

        // Deve disparar notificação de seguidor
        final latestNotif = notifService.notifications.first;
        expect(latestNotif.type, equals('follow'));
        expect(latestNotif.title, contains('Novo Seguidor'));
      });

      test('Deve alternar de seguindo para deixar de seguir e decrementar contador', () async {
        // Primeiro segue
        await followService.toggleFollow(
          vendorId: 'v_2',
          followerId: 'client_teste',
          vendorTradeName: 'Ponto do Renato',
        );
        final countAfterFollow = followService.getFollowersCount('v_2');
        expect(followService.isFollowing('v_2'), isTrue);

        // Agora deixa de seguir
        final followed = await followService.toggleFollow(
          vendorId: 'v_2',
          followerId: 'client_teste',
        );

        expect(followed, isFalse);
        expect(followService.isFollowing('v_2'), isFalse);
        expect(followService.getFollowersCount('v_2'), equals(countAfterFollow - 1));
      });
    });

    // =========================================================================
    // 4. DENUNCIAR POSTAGEM / PERFIL (MODERAÇÃO)
    // =========================================================================
    group('4. Denúncia de Postagem e Perfil (Moderação)', () {
      test('ReportModel serializa e desserializa corretamente via JSON', () {
        final report = ReportModel(
          id: 'rep_1',
          reporterId: 'u_client_1',
          targetType: ReportTargetType.post,
          targetId: 'post_1',
          targetTitle: 'Pastel de Carne',
          reason: 'Conteúdo impróprio ou ofensivo',
          description: 'Foto não condiz com o produto real.',
        );

        final json = report.toJson();
        expect(json['id'], equals('rep_1'));
        expect(json['target_type'], equals('post'));
        expect(json['reason'], equals('Conteúdo impróprio ou ofensivo'));

        final fromJson = ReportModel.fromJson(json);
        expect(fromJson.id, equals('rep_1'));
        expect(fromJson.targetType, equals(ReportTargetType.post));
        expect(fromJson.targetTitle, equals('Pastel de Carne'));
        expect(fromJson.description, equals('Foto não condiz com o produto real.'));
        expect(fromJson.status, equals('pending'));
      });

      test('Deve submeter denúncia de postagem com sucesso', () async {
        final report = await moderationService.submitReport(
          reporterId: 'u_test_reporter',
          targetType: ReportTargetType.post,
          targetId: 'post_1',
          targetTitle: 'Pastel de Carne',
          reason: 'Preço abusivo ou incorreto',
          description: 'Na placa física o valor está diferente.',
        );

        expect(report.id, isNotEmpty);
        expect(report.targetType, equals(ReportTargetType.post));
        expect(report.targetTitle, equals('Pastel de Carne'));
        expect(moderationService.hasReported(reporterId: 'u_test_reporter', targetId: 'post_1'), isTrue);
        expect(moderationService.reports.length, equals(1));
      });

      test('Deve submeter denúncia de vendedor/perfil com sucesso', () async {
        final report = await moderationService.submitReport(
          reporterId: 'u_test_reporter',
          targetType: ReportTargetType.vendor,
          targetId: 'v_renato',
          targetTitle: 'Ponto do Renato',
          reason: 'Vendedor ausente no ponto informado',
        );

        expect(report.targetType, equals(ReportTargetType.vendor));
        expect(report.reason, equals('Vendedor ausente no ponto informado'));
        expect(moderationService.hasReported(reporterId: 'u_test_reporter', targetId: 'v_renato'), isTrue);
      });

      test('Não deve permitir denúncia sem motivo especificado', () async {
        expect(
          () => moderationService.submitReport(
            reporterId: 'u_test',
            targetType: ReportTargetType.post,
            targetId: 'post_1',
            targetTitle: 'Post Teste',
            reason: '   ',
          ),
          throwsException,
        );
      });

      test('Não deve permitir enviar denúncia duplicada pelo mesmo usuário', () async {
        await moderationService.submitReport(
          reporterId: 'u_duplicado',
          targetType: ReportTargetType.post,
          targetId: 'post_1',
          targetTitle: 'Pastel de Carne',
          reason: 'Spam',
        );

        expect(
          () => moderationService.submitReport(
            reporterId: 'u_duplicado',
            targetType: ReportTargetType.post,
            targetId: 'post_1',
            targetTitle: 'Pastel de Carne',
            reason: 'Spam novamente',
          ),
          throwsException,
        );
      });
    });
  });
}
