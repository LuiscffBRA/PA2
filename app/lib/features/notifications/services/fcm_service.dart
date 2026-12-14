import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Handler obrigatório de segundo plano para Firebase Cloud Messaging
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

class FcmService {
  static final FcmService _instance = FcmService._internal();
  factory FcmService() => _instance;
  FcmService._internal();

  StreamSubscription<String>? _tokenRefreshSub;
  bool _initialized = false;

  /// Inicializa Firebase Core e registra listener de atualização de token
  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      _tokenRefreshSub ??= FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
        _saveTokenToSupabase(newToken);
      });
      _initialized = true;
    } catch (e) {
      debugPrint('Aviso Firebase/FCM initialize: $e');
    }
  }

  /// Solicita permissão do sistema (Android 13+/iOS) e sincroniza o token FCM no Supabase
  Future<void> requestPermissionAndSyncToken() async {
    if (kIsWeb) return;
    try {
      await initialize();
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        final token = await messaging.getToken();
        if (token != null && token.isNotEmpty) {
          await _saveTokenToSupabase(token);
        }
      }
    } catch (e) {
      debugPrint('Aviso FCM requestPermissionAndSyncToken: $e');
    }
  }

  /// Sincroniza o token (e solicita permissão do sistema caso ainda não tenha sido pedida)
  Future<void> syncTokenIfPermitted() async {
    if (kIsWeb) return;
    try {
      await initialize();
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null && token.isNotEmpty) {
          await _saveTokenToSupabase(token);
        }
      } else if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        await requestPermissionAndSyncToken();
      }
    } catch (e) {
      debugPrint('Aviso FCM syncTokenIfPermitted: $e');
    }
  }

  Future<void> _saveTokenToSupabase(String token) async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null || userId.isEmpty) return;

      await client
          .from('profiles')
          .update({'fcm_token': token})
          .eq('id', userId);
    } catch (e) {
      debugPrint('Aviso Supabase (salvar fcm_token): $e');
    }
  }

  void dispose() {
    _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
  }
}
