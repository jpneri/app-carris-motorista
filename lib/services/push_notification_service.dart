import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../app_navigator.dart';
import '../firebase_options.dart';
import '../api/auth_service.dart';
import '../notifications/notifications_page.dart';
import 'campos_app_link_mapper.dart';
import 'preferences_service.dart';
import 'global_refresh_service.dart';
import 'notification_action_navigator.dart';
import 'shell_tab_navigation.dart';

/// Handler num isolate separado: só é registado em `main()` quando há config Firebase válida.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (!DefaultFirebaseOptions.configurationLooksComplete) return;
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (e, st) {
    debugPrint('firebaseMessagingBackgroundHandler: $e\n$st');
  }
}

class PushNotificationService {
  PushNotificationService._();

  /// Garante listeners FCM apenas uma vez (independente do resultado da 1ª tentativa Firebase).
  static bool _messagingHooked = false;
  static Map<String, String>? _pendingOpenData;

  static Map<String, dynamic>? _acaoFromData(Map<String, dynamic> raw) {
    final acaoRaw = raw['acao'];
    if (acaoRaw is String && acaoRaw.trim().isNotEmpty) {
      try {
        final decoded = json.decode(acaoRaw);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    // Backend pode enviar `acao` já como map em ambientes tipo teste (FCM só strings em produção).
    if (acaoRaw is Map) {
      return Map<String, dynamic>.from(acaoRaw);
    }
    final tipo = raw['tipo']?.toString();
    final rota = raw['rota']?.toString();
    if (tipo != null &&
        tipo.toLowerCase() == 'navegar' &&
        rota != null &&
        rota.isNotEmpty) {
      Map<String, dynamic>? parametros;
      final paramsRaw = raw['parametros'];
      if (paramsRaw != null &&
          paramsRaw.toString().trim().isNotEmpty &&
          paramsRaw.toString().trim().toLowerCase() != 'null') {
        if (paramsRaw is Map) {
          parametros = Map<String, dynamic>.from(paramsRaw);
        }
        if (paramsRaw is String) {
          try {
            final p = json.decode(paramsRaw);
            if (p is Map) parametros = Map<String, dynamic>.from(p);
          } catch (_) {}
        }
      }
      return {
        'tipo': 'navegar',
        'rota': rota,
        if (parametros != null) 'parametros': parametros,
      };
    }
    return null;
  }

  /// Compatível com NotificacaoQueueHelper no backend: `cta_url` só quando não há
  /// acao/rota/decodificável `deep_link` (legado ou HTTP).
  static Map<String, dynamic>? _acaoFromCtaUrl(Map<String, dynamic> raw) {
    final cta = raw['cta_url']?.toString().trim();
    if (cta == null || cta.isEmpty) return null;
    final deeplinkAcao = CamposAppLinkMapper.tryParseFromString(cta);
    if (deeplinkAcao != null) return deeplinkAcao;
    return {
      'tipo': 'navegar',
      'rota': cta,
    };
  }

  /// `acao` JSON da API, campos `tipo`/`rota`/`parametros`, `cta_url`,
  /// ou URL `deep_link`/variantes/`camposapp://` nos values.
  static Map<String, dynamic>? resolveNavigationAcao(Map<String, dynamic> raw) {
    final fromAcao = _acaoFromData(raw);
    if (fromAcao != null) return fromAcao;

    const linkKeys = <String>[
      'deep_link',
      'deeplink',
      'deepLink',
      'link',
      'url',
      'campos_link',
      'camposLink',
    ];
    for (final k in linkKeys) {
      final acao = CamposAppLinkMapper.tryParseFromString(raw[k]?.toString());
      if (acao != null) return acao;
    }
    for (final e in raw.entries) {
      final s = e.value?.toString().trim() ?? '';
      if (s.startsWith('camposapp://')) {
        final acao = CamposAppLinkMapper.tryParseFromString(s);
        if (acao != null) return acao;
      }
    }

    final fromCta = _acaoFromCtaUrl(raw);
    if (fromCta != null) return fromCta;

    return null;
  }

  /// Texto útil para SnackBar em primeiro plano (FCM só `data`).
  static String _truncateSnackTitle(String s) {
    if (s.length <= 120) return s;
    return '${s.substring(0, 117)}…';
  }

  static String? _imageUrlFromPushData(Map<String, dynamic> data) {
    const keys = <String>[
      'imagem',
      'image_url',
      'image',
      'thumbnail',
      'thumb',
    ];
    for (final k in keys) {
      final s = data[k]?.toString().trim();
      if (s != null &&
          s.length > 8 &&
          (s.startsWith('http://') || s.startsWith('https://'))) {
        return s;
      }
    }
    return null;
  }

  static Future<String> currentToken() async {
    try {
      if (Firebase.apps.isEmpty) return '';
      final t = await FirebaseMessaging.instance.getToken();
      return (t ?? '').trim();
    } catch (e) {
      debugPrint('PushNotificationService.currentToken: $e');
      return '';
    }
  }

  /// Liga FCM listeners e pedido de permissão.
  static Future<bool> bootstrapMessagingLayer() async {
    if (!DefaultFirebaseOptions.configurationLooksComplete) return false;
    if (Firebase.apps.isEmpty) return false;
    if (_messagingHooked) return true;

    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      Future<void> registerDeviceIfLoggedIn() async {
        final prefs = PreferencesService();
        await prefs.init();
        if (!(await prefs.getIsLoggedIn())) return;
        await AuthService(http.Client()).updateDevice();
      }

      await registerDeviceIfLoggedIn();

      FirebaseMessaging.instance.onTokenRefresh.listen((_) {
        registerDeviceIfLoggedIn();
      });

      FirebaseMessaging.onMessage.listen((RemoteMessage msg) async {
        GlobalRefreshService.refreshPointsAndNotifications();

        final ctx = rootNavigatorKey.currentContext;
        if (ctx == null || !ctx.mounted) return;

        final data = Map<String, dynamic>.from(
          msg.data.map((k, v) => MapEntry(k, v)),
        );

        final notifTitulo = msg.notification?.title?.toString().trim();
        final dataTitulo = data['titulo']?.toString().trim();
        final dataCorpo =
            data['mensagem']?.toString().trim() ?? ''; // ~2000 no servidor

        String title;
        if (notifTitulo != null && notifTitulo.isNotEmpty) {
          title = _truncateSnackTitle(notifTitulo);
        } else if (dataTitulo != null && dataTitulo.isNotEmpty) {
          title = _truncateSnackTitle(dataTitulo);
        } else if (dataCorpo.isNotEmpty) {
          title = _truncateSnackTitle(dataCorpo);
        } else {
          title = 'Notificação';
        }

        final imageUrl = _imageUrlFromPushData(data);
        final Widget snackContent = imageUrl != null
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.network(
                      imageUrl,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(
                        width: 44,
                        height: 44,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(title)),
                ],
              )
            : Text(title);

        ScaffoldMessenger.of(ctx).showSnackBar(
          SnackBar(
            content: snackContent,
            action: SnackBarAction(
              label: 'Abrir inbox',
              onPressed: () async {
                final acao = resolveNavigationAcao(data);
                if (acao != null && ctx.mounted) {
                  final opened = await NotificationActionNavigator
                      .navigateIfPossible(
                    ctx,
                    acao: acao,
                    onShellNavigate: mainShellSwitchTab,
                  );
                  if (opened) return;
                }
                if (ctx.mounted) {
                  await Navigator.of(ctx).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => const NotificationsPage(),
                    ),
                  );
                }
              },
            ),
          ),
        );
      });

      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        _pendingOpenData =
            initial.data.map((k, v) => MapEntry(k, v?.toString() ?? ''));
      }

      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage m) {
        _pendingOpenData =
            m.data.map((k, v) => MapEntry(k, v?.toString() ?? ''));
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(
            PushNotificationService.consumePendingNavigationIfLoggedIn(),
          );
        });
      });

      _messagingHooked = true;
    } catch (e, st) {
      debugPrint('bootstrapMessagingLayer: $e\n$st');
      _messagingHooked = false;
      return Firebase.apps.isNotEmpty;
    }

    return Firebase.apps.isNotEmpty;
  }

  static Future<bool> firebaseInitializeAttempt() async {
    if (!DefaultFirebaseOptions.configurationLooksComplete) return false;
    if (Firebase.apps.isNotEmpty) return true;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      ).timeout(const Duration(seconds: 20));
      return true;
    } catch (e, st) {
      debugPrint('Firebase.initializeApp falhou ($e)\n$st');
      debugPrint(
        'Configure o projeto real com `flutterfire configure` (substituir placeholders).',
      );
      return false;
    }
  }

  /// À espera da árvore e login; usar [MainNavigation] após primeiro frame.
  static Future<void> consumePendingNavigationIfLoggedIn() async {
    final data = _pendingOpenData;
    if (data == null || data.isEmpty) return;

    final prefs = PreferencesService();
    await prefs.init();
    if (!(await prefs.getIsLoggedIn())) return;

    final ctx = rootNavigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;

    final map = Map<String, dynamic>.from(data);
    final acao = resolveNavigationAcao(map);
    if (acao == null) {
      _pendingOpenData = null;
      return;
    }

    _pendingOpenData = null;

    await NotificationActionNavigator.navigateIfPossible(
      ctx,
      acao: acao,
      onShellNavigate: mainShellSwitchTab,
    );
  }
}
