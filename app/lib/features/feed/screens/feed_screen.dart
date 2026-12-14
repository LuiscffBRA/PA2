import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pa2/core/theme/app_theme.dart';
import 'package:pa2/features/auth/services/auth_service.dart';
import 'package:pa2/features/notifications/services/notification_service.dart';
import 'package:pa2/features/notifications/widgets/notifications_modal.dart';
import 'package:pa2/features/profile/services/follow_service.dart';
import '../models/food_catalog.dart';
import '../models/post_model.dart';
import '../services/feed_service.dart';
import '../widgets/post_card_widget.dart';
import '../widgets/post_details_modal.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _feedService = FeedService();
  final _authService = AuthService();
  final _notifService = NotificationService();
  final _followService = FollowService();

  String? _selectedCategoryFilter;
  final String _searchQuery = '';
  static const String _suggestionsKey = '🌟 Para Você';
  static const String _followingKey = '👥 Seguindo';

  @override
  void initState() {
    super.initState();
    _feedService.addListener(_onFeedChanged);
    _notifService.addListener(_onFeedChanged);
    _followService.addListener(_onFeedChanged);
    _feedService.refresh();
    _notifService.refresh();
  }

  @override
  void dispose() {
    _feedService.removeListener(_onFeedChanged);
    _notifService.removeListener(_onFeedChanged);
    _followService.removeListener(_onFeedChanged);
    super.dispose();
  }

  void _onFeedChanged() {
    if (mounted) setState(() {});
  }

  Widget _buildSuggestedThumbnail(String? imageSource) {
    if (imageSource == null || imageSource.isEmpty) {
      return Container(
        color: Colors.grey.shade200,
        child: const Center(child: Icon(Icons.fastfood, size: 28, color: Colors.grey)),
      );
    }
    if (imageSource.startsWith('assets/')) {
      return Image.asset(imageSource, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.fastfood));
    }
    final isLocalFile = !imageSource.startsWith('http://') && !imageSource.startsWith('https://');
    if (isLocalFile && !kIsWeb) {
      final file = File(imageSource);
      if (file.existsSync()) {
        return Image.file(file, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.fastfood));
      }
    }
    return Image.network(imageSource, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.fastfood));
  }

  Widget _buildSuggestionsCarousel(BuildContext context, List<PostModel> suggestions) {
    if (suggestions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.auto_awesome, color: Colors.amber, size: 20),
                  SizedBox(width: 6),
                  Text(
                    'Sugestões Para Você',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: () {
                  setState(() {
                    _selectedCategoryFilter = _suggestionsKey;
                  });
                },
                child: const Text(
                  'Ver todas',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 180,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: suggestions.length,
            itemBuilder: (context, index) {
              final post = suggestions[index];
              return Container(
                width: 140,
                margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => PostDetailsModal(post: post),
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 85,
                          width: double.infinity,
                          child: _buildSuggestedThumbnail(post.imageUrl),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                post.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'R\$ ${post.price.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.secondaryColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(Icons.favorite, size: 11, color: Colors.red),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${post.likesCount}',
                                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      post.category ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(fontSize: 9, color: AppTheme.primaryColor),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;
    final suggestedPosts = _feedService.getSuggestedPosts(userId: user?.id);

    final allPosts = _searchQuery.isEmpty
        ? _feedService.posts
        : _feedService.searchPosts(_searchQuery);

    List<PostModel> filteredPosts;
    if (_selectedCategoryFilter == _suggestionsKey) {
      filteredPosts = suggestedPosts;
    } else if (_selectedCategoryFilter == _followingKey) {
      filteredPosts = allPosts.where((p) => _followService.isFollowing(p.vendorId)).toList();
    } else {
      filteredPosts = _selectedCategoryFilter == null
          ? allPosts
          : allPosts.where((p) => p.category == _selectedCategoryFilter).toList();
    }

    final unreadNotifs = _notifService.unreadCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AchaNaRua Feed'),
        elevation: 0,
        actions: [
          // Notificações de anúncio / nova postagem (Onda 4)
          IconButton(
            icon: Badge(
              isLabelVisible: unreadNotifs > 0,
              label: Text(unreadNotifs > 99 ? '99+' : unreadNotifs.toString()),
              child: const Icon(Icons.notifications_outlined),
            ),
            tooltip: 'Notificações',
            onPressed: () => NotificationsModal.show(context),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Atualizar Feed',
            onPressed: () => _feedService.refresh(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _feedService.refresh();
        },
        child: ListView(
          padding: const EdgeInsets.only(top: 10, bottom: 80),
          children: [
            // Cartão de identificação do Usuário logado
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
              child: Card(
                elevation: 1,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppTheme.primaryLight,
                        child: Icon(
                          user?.isVendor == true ? Icons.storefront : Icons.person,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user != null ? 'Olá, ${user.name}!' : 'Bem-vindo!',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              user?.isVendor == true
                                  ? 'Ponto: ${user?.tradeName ?? ""}'
                                  : 'Cliente da Vizinhança',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Barra de Filtros de Categoria + Sugestões (Onda 4)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  // Filtro: Todos
                  Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: FilterChip(
                      selected: _selectedCategoryFilter == null,
                      label: const Text('Todos'),
                      onSelected: (_) {
                        setState(() => _selectedCategoryFilter = null);
                      },
                      selectedColor: AppTheme.primaryColor,
                      labelStyle: TextStyle(
                        color: _selectedCategoryFilter == null ? Colors.white : AppTheme.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  // Filtro: 🌟 Para Você (Sugestões - Onda 4)
                  Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: FilterChip(
                      selected: _selectedCategoryFilter == _suggestionsKey,
                      avatar: const Icon(Icons.auto_awesome, size: 16, color: Colors.amber),
                      label: const Text('Para Você'),
                      onSelected: (_) {
                        setState(() {
                          _selectedCategoryFilter = _selectedCategoryFilter == _suggestionsKey ? null : _suggestionsKey;
                        });
                      },
                      selectedColor: Colors.deepOrange,
                      labelStyle: TextStyle(
                        color: _selectedCategoryFilter == _suggestionsKey ? Colors.white : AppTheme.textPrimary,
                        fontWeight: _selectedCategoryFilter == _suggestionsKey ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),

                  // Filtro: 👥 Seguindo (Onda 5)
                  Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: FilterChip(
                      selected: _selectedCategoryFilter == _followingKey,
                      avatar: const Icon(Icons.people, size: 16, color: Colors.green),
                      label: const Text('Seguindo'),
                      onSelected: (_) {
                        setState(() {
                          _selectedCategoryFilter = _selectedCategoryFilter == _followingKey ? null : _followingKey;
                        });
                      },
                      selectedColor: Colors.teal.shade700,
                      labelStyle: TextStyle(
                        color: _selectedCategoryFilter == _followingKey ? Colors.white : AppTheme.textPrimary,
                        fontWeight: _selectedCategoryFilter == _followingKey ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),

                  // Categorias do Cardápio
                  ...FoodCatalog.categories.map((cat) {
                    final isSelected = _selectedCategoryFilter == cat.name;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: FilterChip(
                        selected: isSelected,
                        label: Text('${cat.icon} ${cat.name}'),
                        onSelected: (_) {
                          setState(() {
                            _selectedCategoryFilter = isSelected ? null : cat.name;
                          });
                        },
                        selectedColor: AppTheme.primaryColor,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : AppTheme.textPrimary,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // Carrossel de Sugestões de Conteúdo (Onda 4 - visível na visualização inicial 'Todos')
            if (_selectedCategoryFilter == null && suggestedPosts.isNotEmpty)
              _buildSuggestionsCarousel(context, suggestedPosts),

            const SizedBox(height: 8),

            // Lista Principal de Postagens
            if (filteredPosts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(40.0),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.fastfood_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 14),
                      Text(
                        _selectedCategoryFilter == _suggestionsKey
                            ? 'Ainda não encontramos sugestões personalizadas.\nInteraja com o feed para calibrar!'
                            : (_selectedCategoryFilter == _followingKey
                                ? 'Você ainda não segue nenhum vendedor.\nVisite o perfil de um comerciante para acompanhar suas novidades!'
                                : (_selectedCategoryFilter == null
                                    ? 'Nenhuma postagem no momento.\nSeja o primeiro a publicar!'
                                    : 'Nenhuma postagem em "$_selectedCategoryFilter".')),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 15),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...filteredPosts.map((p) => PostCardWidget(post: p)),
          ],
        ),
      ),
    );
  }
}
