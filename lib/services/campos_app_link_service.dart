import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app_navigator.dart';
import 'preferences_service.dart';
import 'campos_app_link_mapper.dart';
import 'notification_action_navigator.dart';
import 'shell_tab_navigation.dart';

/// Recebe `camposapp://` (arranque e enquanto a app está aberta) e navega quando
/// o utilizador está autenticado e há [rootNavigatorKey] montado.
class CamposAppLinkService {
  CamposAppLinkService._();

  static final AppLinks _appLinks = AppLinks();
  static StreamSubscription<Uri>? _sub;
  static bool _listening = false;
  static Uri? _pendingUri;

  /// Chamar antes de [runApp] para não perder o link frio ao abrir a app pelo URL.
  static Future<void> captureInitialUri() async {
    if (kIsWeb) return;
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null && initial.scheme.toLowerCase() == 'camposapp') {
        _pendingUri = initial;
      }
    } catch (e, st) {
      debugPrint('CamposAppLinkService captureInitialUri: $e\n$st');
    }
  }

  /// Liga o stream após arranque (pode repetir-safe).
  static void listenIncomingLinks() {
    if (kIsWeb || _listening) return;
    _listening = true;
    _sub = _appLinks.uriLinkStream.listen(
      (Uri uri) {
        if (uri.scheme.toLowerCase() != 'camposapp') return;
        _pendingUri = uri;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(consumePendingIfLoggedIn());
        });
      },
      onError: (Object e, StackTrace st) {
        debugPrint('CamposAppLinkService stream: $e\n$st');
      },
    );
  }

  static void dispose() {
    _sub?.cancel();
    _sub = null;
    _listening = false;
  }

  /// Enfileira um URI (ex.: vindo de notificação) para consumo no próximo frame.
  static void enqueueUri(Uri uri) {
    if (uri.scheme.toLowerCase() != 'camposapp') return;
    _pendingUri = uri;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(consumePendingIfLoggedIn());
    });
  }

  static Future<void> consumePendingIfLoggedIn() async {
    final uri = _pendingUri;
    if (uri == null) return;

    final prefs = PreferencesService();
    await prefs.init();
    if (!(await prefs.getIsLoggedIn())) return;

    final ctx = rootNavigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;

    final acao = CamposAppLinkMapper.uriToAcao(uri);
    _pendingUri = null;

    if (acao == null) return;

    await NotificationActionNavigator.navigateIfPossible(
      ctx,
      acao: acao,
      onShellNavigate: mainShellSwitchTab,
    );
  }
}
