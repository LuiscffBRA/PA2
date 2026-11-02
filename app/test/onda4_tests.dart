import 'package:flutter_test/flutter_test.dart';
import 'package:pa2/core/utils/share_helper.dart';
import 'package:pa2/features/auth/models/user_model.dart';
import 'package:pa2/features/feed/models/post_model.dart';
import 'package:pa2/features/feed/services/feed_service.dart';
import 'package:pa2/features/notifications/models/notification_model.dart';
import 'package:pa2/features/notifications/services/notification_service.dart';

void main() {
  group('Onda 4 - Descoberta & Alertas', () {
    late FeedService feedService;
    late NotificationService notifService;

    setUp(() {
      feedService = FeedService();
      feedService.reset();

      notifService = NotificationService();
      notifService.reset();
    });

    group('1. Editar Legenda e Preço da Postagem', () {
      test('Deve atualizar a legenda, título e preço da postagem com sucesso', () async {
        final originalPost = feedService.posts.firstWhere((p) => p.id == 'post_1');
        expect(originalPost.title, equals('Pastel de Carne com Queijo na Hora'));
        expect(originalPost.price, equals(9.50));

        final updated = await feedService.updatePost(
          postId: 'post_1',
          vendorId: originalPost.vendorId,
          title: 'Pastel Especial de Carne e Queijo Crocante',
          description: 'Nova receita artesanal com queijo derretido e massa folhada.',
          price: 11.00,
        );

        expect(updated.title, equals('Pastel Especial de Carne e Queijo Crocante'));
        expect(updated.description, equals('Nova receita artesanal com queijo derretido e massa folhada.'));
        expect(updated.price, equals(11.00));

        // Verifica reflexo na lista em memória do feedService
        final postInFeed = feedService.posts.firstWhere((p) => p.id == 'post_1');
        expect(postInFeed.title, equals('Pastel Especial de Carne e Queijo Crocante'));
        expect(postInFeed.price, equals(11.00));
      });

      test('Não deve permitir edição por usuário que não seja o autor', () async {
        final originalPost = feedService.posts.firstWhere((p) => p.id == 'post_1');

        expect(
          () => feedService.updatePost(
            postId: originalPost.id,
            vendorId: 'outro_vendedor_hacker',
            title: 'Tentativa de Hack',
          ),
          throwsException,
        );
      });

      test('Não deve permitir legenda vazia', () async {
        final originalPost = feedService.posts.firstWhere((p) => p.id == 'post_1');

        expect(
          () => feedService.updatePost(
            postId: originalPost.id,
            vendorId: originalPost.vendorId,
            description: '   ',
          ),
          throwsException,
        );
      });

      test('Não deve permitir preço zero ou negativo', () async {
        final originalPost = feedService.posts.firstWhere((p) => p.id == 'post_1');

        expect(
          () => feedService.updatePost(
            postId: originalPost.id,
            vendorId: originalPost.vendorId,
            price: -5.00,
          ),
          throwsException,
        );

        expect(
          () => feedService.updatePost(
            postId: originalPost.id,
            vendorId: originalPost.vendorId,
            price: 0,
          ),
          throwsException,
        );
      });
    });

    group('2. Compartilhar Link (Perfil e Produto)', () {
      test('Deve gerar links diretos consistentes para postagens e perfis', () {
        final postLink = ShareHelper.getPostLink('post_123');
        expect(postLink, equals('https://achananrua.app/post/post_123'));

        final vendorLink = ShareHelper.getVendorLink('v_456');
        expect(vendorLink, equals('https://achananrua.app/vendor/v_456'));
      });

      test('Deve formatar mensagem de compartilhamento de postagem com dados completos', () {
        final post = PostModel(
          id: 'post_share_test',
          vendorId: 'v_test',
          vendorName: 'Kátia da Silva',
          vendorTradeName: 'Kátia Salgados',
          vendorReferencePoint: 'Praça Central - Barraca 1',
          title: 'Coxinha Cremosa',
          description: 'Massa de batata recheada com muito frango desfiado.',
          price: 7.50,
        );

        final message = ShareHelper.formatPostMessage(post);
        expect(message, contains('Coxinha Cremosa'));
        expect(message, contains('7.50'));
        expect(message, contains('Kátia Salgados'));
        expect(message, contains('Praça Central - Barraca 1'));
        expect(message, contains('https://achananrua.app/post/post_share_test'));
      });

      test('Deve formatar mensagem de compartilhamento de perfil com dados do vendedor', () {
        final vendor = UserModel(
          id: 'v_renato',
          name: 'Renato Silva',
          email: 'renato@teste.com',
          userType: UserType.vendor,
          tradeName: 'Ponto do Renato Tapiocas',
          bio: 'Tapiocas e cuscuz feitos com amor e tradição nordestina.',
          referencePoint: 'Ao lado do metrô',
          phone: '(11) 98888-7777',
        );

        final message = ShareHelper.formatVendorMessage(vendor);
        expect(message, contains('Ponto do Renato Tapiocas'));
        expect(message, contains('tradição nordestina'));
        expect(message, contains('Ao lado do metrô'));
        expect(message, contains('(11) 98888-7777'));
        expect(message, contains('https://achananrua.app/vendor/v_renato'));
      });
    });

    group('3. Sugestão de Conteúdos no Feed', () {
      test('Deve retornar postagens ordenadas por relevância e engajamento', () {
        final suggestions = feedService.getSuggestedPosts(limit: 5);
        expect(suggestions, isNotEmpty);
        expect(suggestions.length, lessThanOrEqualTo(5));

        // O primeiro item deve ter engajamento substancial
        final top = suggestions.first;
        expect(top.likesCount + top.commentsCount, greaterThan(0));
      });

      test('Respeita o limite solicitado de sugestões', () {
        final suggestions = feedService.getSuggestedPosts(limit: 2);
        expect(suggestions.length, equals(2));
      });
    });

    group('4. Notificação de Anúncio / Nova Postagem', () {
      test('NotificationModel serializa e desserializa corretamente', () {
        final notif = NotificationModel(
          id: 'n_1',
          title: 'Novo Anúncio',
          message: 'Lanche novo no ar!',
          type: 'new_post',
          postId: 'post_10',
          vendorId: 'v_10',
          isRead: false,
        );

        final json = notif.toJson();
        expect(json['id'], equals('n_1'));
        expect(json['title'], equals('Novo Anúncio'));
        expect(json['post_id'], equals('post_10'));

        final fromJson = NotificationModel.fromJson(json);
        expect(fromJson.id, equals('n_1'));
        expect(fromJson.message, equals('Lanche novo no ar!'));
        expect(fromJson.isRead, isFalse);
      });

      test('Deve adicionar notificação e atualizar contador de não lidas', () async {
        final initialUnread = notifService.unreadCount;

        await notifService.addNotification(
          title: '🔥 Promoção Relâmpago!',
          message: 'Desconto de 20% no pastel até as 18h.',
          type: 'promo',
        );

        expect(notifService.unreadCount, equals(initialUnread + 1));
        expect(notifService.notifications.first.title, equals('🔥 Promoção Relâmpago!'));
      });

      test('notifyNewPost deve criar notificação com texto personalizado', () async {
        final notif = await notifService.notifyNewPost(
          vendorTradeName: 'Kátia Salgados',
          postTitle: 'Pastel de Palmito',
          price: 9.00,
          postId: 'post_palmito',
          vendorId: 'v_katia',
        );

        expect(notif.title, contains('Kátia Salgados'));
        expect(notif.message, contains('Pastel de Palmito'));
        expect(notif.message, contains('9.00'));
        expect(notif.postId, equals('post_palmito'));
      });

      test('markAsRead e markAllAsRead devem marcar notificações como lidas', () {
        final firstNotif = notifService.notifications.firstWhere((n) => !n.isRead);
        notifService.markAsRead(firstNotif.id);

        final updatedNotif = notifService.notifications.firstWhere((n) => n.id == firstNotif.id);
        expect(updatedNotif.isRead, isTrue);

        notifService.markAllAsRead();
        expect(notifService.unreadCount, equals(0));
      });

      test('createPost no FeedService deve disparar automaticamente notificação de novo anúncio', () async {
        final initialNotifCount = notifService.notifications.length;

        final vendor = UserModel(
          id: 'v_auto_notif',
          name: 'Comerciante Notif',
          email: 'notif@teste.com',
          userType: UserType.vendor,
          tradeName: 'Lanches Notif',
        );

        await feedService.createPost(
          vendor: vendor,
          title: 'Bolo de Cenoura com Chocolate',
          description: 'Bolo caseiro com cobertura farta.',
          price: 8.50,
        );

        expect(notifService.notifications.length, equals(initialNotifCount + 1));
        final latest = notifService.notifications.first;
        expect(latest.title, contains('Lanches Notif'));
        expect(latest.message, contains('Bolo de Cenoura com Chocolate'));
        expect(latest.type, equals('new_post'));
      });
    });
  });
}
