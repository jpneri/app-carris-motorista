import 'package:flutter/foundation.dart';

/// ValueNotifier global para notificar atualização de pontos e notificações
final ValueNotifier<bool> globalRefreshNotifier = ValueNotifier<bool>(false);

/// Serviço para atualizar pontos e notificações globalmente
class GlobalRefreshService {
  /// Força atualização de pontos e notificações em todas as páginas
  static void refreshPointsAndNotifications() {
    globalRefreshNotifier.value = !globalRefreshNotifier.value;
  }
}

