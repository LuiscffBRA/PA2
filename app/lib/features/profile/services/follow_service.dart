import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pa2/features/notifications/services/notification_service.dart';

class FollowService extends ChangeNotifier {
  static final FollowService _instance = FollowService._internal();
  factory FollowService() => _instance;

  static const String _prefsFollowingKey = 'user_following_vendors_list_v2';
  static const String _prefsCountsKey = 'vendor_followers_counts_map_v2';

  FollowService._internal() {
    _initSeedFollows();
    _loadFromLocalPrefs();
  }

  // IDs de vendedores que o usuário atual segue
  final Set<String> _followingVendorIds = {};

  // Contagem de seguidores por vendedor
  final Map<String, int> _followersCount = {};

  Set<String> get followingVendorIds => Set.unmodifiable(_followingVendorIds);

  void _initSeedFollows() {
    // Contagem inicial de demonstração
    _followersCount['v_1'] = 48; // Kátia
    _followersCount['v_2'] = 35; // Renato
    _followersCount['v_10'] = 29; // Clara
  }

  Future<void> _loadFromLocalPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedFollowing = prefs.getStringList(_prefsFollowingKey);
      if (savedFollowing != null && savedFollowing.isNotEmpty) {
        _followingVendorIds.addAll(savedFollowing);
      }
      final savedCountsJson = prefs.getString(_prefsCountsKey);
      if (savedCountsJson != null) {
        final Map<String, dynamic> decoded = jsonDecode(savedCountsJson);
        decoded.forEach((key, value) {
          if (value is num) {
            _followersCount[key] = value.toInt();
          }
        });
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Aviso: Falha ao carregar follows locais do SharedPreferences ($e)');
    }
  }

  Future<void> _saveToLocalPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsFollowingKey, _followingVendorIds.toList());
      await prefs.setString(_prefsCountsKey, jsonEncode(_followersCount));
    } catch (e) {
      debugPrint('Aviso: Falha ao salvar follows no SharedPreferences ($e)');
    }
  }

  /// Verifica se o usuário atual segue determinado vendedor
  bool isFollowing(String vendorId) {
    return _followingVendorIds.contains(vendorId);
  }

  /// Retorna o número de seguidores de um vendedor
  int getFollowersCount(String vendorId) {
    return _followersCount[vendorId] ?? 0;
  }

  /// Carrega os vendedores que o usuário segue do Supabase e sincroniza com o cache local
  Future<void> loadFollows(String followerId) async {
    await _loadFromLocalPrefs();

    try {
      final client = Supabase.instance.client;
      final response = await client
          .from('follows')
          .select('vendor_id')
          .eq('follower_id', followerId);

      for (final row in response as List) {
        final vId = row['vendor_id']?.toString();
        if (vId != null && vId.isNotEmpty) {
          _followingVendorIds.add(vId);
        }
      }
      await _saveToLocalPrefs();
      notifyListeners();
    } catch (e) {
      debugPrint('Aviso Supabase (Carregar follows em fallback/offline): $e');
    }
  }

  /// Alterna entre seguir e deixar de seguir um vendedor (Onda 5)
  Future<bool> toggleFollow({
    required String vendorId,
    required String followerId,
    String? vendorTradeName,
  }) async {
    final currentlyFollowing = isFollowing(vendorId);

    if (currentlyFollowing) {
      // Deixar de seguir
      _followingVendorIds.remove(vendorId);
      final count = _followersCount[vendorId] ?? 1;
      _followersCount[vendorId] = (count > 0) ? count - 1 : 0;
      notifyListeners();
      await _saveToLocalPrefs();

      try {
        final client = Supabase.instance.client;
        await client
            .from('follows')
            .delete()
            .match({'follower_id': followerId, 'vendor_id': vendorId});
      } catch (e) {
        debugPrint('Aviso Supabase (Unfollow offline/fallback): $e');
      }

      return false;
    } else {
      // Passar a seguir
      _followingVendorIds.add(vendorId);
      final count = _followersCount[vendorId] ?? 0;
      _followersCount[vendorId] = count + 1;
      notifyListeners();
      await _saveToLocalPrefs();

      // Notifica o vendedor sobre o novo seguidor
      try {
        NotificationService().addNotification(
          title: '⭐ Novo Seguidor!',
          message: 'Um novo cliente da vizinhança começou a seguir ${vendorTradeName ?? "o seu ponto comercial"}.',
          type: 'follow',
          vendorId: vendorId,
        );
      } catch (_) {}

      try {
        final client = Supabase.instance.client;
        await client.from('follows').insert({
          'follower_id': followerId,
          'vendor_id': vendorId,
        });
      } catch (e) {
        debugPrint('Aviso Supabase (Follow offline/fallback): $e');
      }

      return true;
    }
  }

  @visibleForTesting
  void reset() {
    _followingVendorIds.clear();
    _followersCount.clear();
    _initSeedFollows();
    notifyListeners();
  }
}
