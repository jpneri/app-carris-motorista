// Mapeamento `acao` da API (campo tipo "navegar", rota + parametros) → ecrãs existentes.
// Rotas estáveis devem ser alinhadas com o backend — ver tratamento por prefixo/palavra-chave.

import 'package:flutter/material.dart';
import '../courses/course_detail_page.dart';
import '../interactions/desafio_page.dart';
import '../interactions/feedback_detail_page.dart';
import '../interactions/quiz_page.dart';
import '../pages/group_members_page.dart';
import 'shell_tab_navigation.dart';

class NotificationActionNavigator {
  NotificationActionNavigator._();

  static int? _asInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim());
    return null;
  }

  static int? _idFromParams(
    Map<String, dynamic>? params,
    List<String> keys,
  ) {
    if (params == null) return null;
    for (final k in keys) {
      final v = _asInt(params[k]);
      if (v != null) return v;
    }
    return null;
  }

  /// Ex.: `/quiz/123`, `.../formacao/5`.
  static int? _trailingNumericId(String rotaNorm) {
    final m = RegExp(r'/(\d+)/?\s*$').firstMatch(rotaNorm);
    if (m != null) return int.tryParse(m.group(1)!);
    return int.tryParse(rotaNorm.trim());
  }

  /// Abre destino quando [acao.tipo] == "navegar".
  /// Retorna `true` se executou navegação (ou mudança de aba útil sem stack).
  static Future<bool> navigateIfPossible(
    BuildContext context, {
    Map<String, dynamic>? acao,
    void Function(int tabIndex)? onShellNavigate,
  }) async {
    if (acao == null) return false;

    final tipoAcao = acao['tipo']?.toString().toLowerCase();
    if (tipoAcao != 'navegar') return false;

    final rotaRaw = acao['rota']?.toString() ?? '';
    final rotaNorm = rotaRaw.toLowerCase().trim();

    final parametrosRaw = acao['parametros'];
    Map<String, dynamic>? params;
    if (parametrosRaw is Map) {
      params = Map<String, dynamic>.from(parametrosRaw);
    }

    void switchTab(int index) {
      final fn = onShellNavigate ?? mainShellSwitchTab;
      fn?.call(index);
    }

    final messenger = ScaffoldMessenger.maybeOf(context);

    bool quizRoute() =>
        rotaNorm.contains('quiz') ||
            (params?.containsKey('quiz_id') ?? false);
    bool feedbackRoute() =>
        rotaNorm.contains('feedback') ||
            (params?.containsKey('feedback_id') ?? false);
    bool desafioRoute() =>
        rotaNorm.contains('desafio') &&
            !(rotaNorm.contains('grupo') ||
                rotaNorm.contains('equipa') ||
                rotaNorm.contains('convite'));
    bool grupoRoute() =>
        rotaNorm.contains('grupo') ||
            rotaNorm.contains('equipa') ||
            rotaNorm.contains('convite') ||
            rotaNorm.contains('membro') ||
            (params?.containsKey('convite_id') ?? false);

    Future<void> push(Widget page) async {
      if (!context.mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => page),
      );
    }

    try {
      if (quizRoute()) {
        final id = _idFromParams(params, const ['quiz_id', 'id']) ??
            _trailingNumericId(rotaNorm);
        if (id != null) {
          await push(QuizPage(
            quizId: id.toString(),
            onNavigate: onShellNavigate ?? mainShellSwitchTab,
          ));
          return true;
        }
      }

      if (feedbackRoute()) {
        final id = _idFromParams(params, const ['feedback_id', 'id']) ??
            _trailingNumericId(rotaNorm);
        if (id != null) {
          await push(FeedbackDetailPage(
            feedbackUuid: id.toString(),
            onNavigate: onShellNavigate ?? mainShellSwitchTab,
          ));
          return true;
        }
      }

      if (desafioRoute()) {
        final id = _idFromParams(params, const ['desafio_id', 'id']) ??
            _trailingNumericId(rotaNorm);
        if (id != null) {
          await push(DesafioPage(
            desafioId: id.toString(),
            onNavigate: onShellNavigate ?? mainShellSwitchTab,
          ));
          return true;
        }
      }

      bool cursoRoute() =>
          rotaNorm.contains('curso') ||
              rotaNorm.contains('cursos') ||
              rotaNorm.contains('formacao') ||
              (params?.containsKey('formacao_id') ?? false) ||
              (params?.containsKey('curso_id') ?? false);

      if (cursoRoute()) {
        final id = _idFromParams(
              params,
              const ['formacao_id', 'curso_id', 'id'],
            ) ??
            _trailingNumericId(rotaNorm);
        switchTab(3);
        if (id != null) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (!context.mounted) return true;
          await push(CourseDetailPage(
            formacaoId: id,
            onNavigate: onShellNavigate ?? mainShellSwitchTab,
          ));
          return true;
        }
        return true;
      }

      if (grupoRoute()) {
        final conviteId = _idFromParams(params, const [
          'convite_id',
          'convite_grupo_id',
          'grupo_id',
          'id',
        ]);
        if (conviteId != null) {
          GroupMembersPage.openWithData('Grupo', conviteId);
          switchTab(15);
          return true;
        }
        switchTab(7);
        return true;
      }

      if (rotaNorm.contains('troca') ||
          rotaNorm.contains('resgate') ||
          (params?.containsKey('troca_id') ?? false)) {
        switchTab(9);
        return true;
      }

      if (rotaNorm.contains('promocao') ||
          rotaNorm.contains('recompensa') ||
          rotaNorm.contains('loja') ||
          rotaNorm.contains('store')) {
        switchTab(1);
        messenger?.showSnackBar(
          const SnackBar(
            content:
                Text('Abra o item na loja a partir das notificações da lista.'),
            duration: Duration(seconds: 3),
          ),
        );
        return true;
      }

      if (rotaNorm.contains('mensagem')) {
        switchTab(14);
        return true;
      }

      if (rotaNorm.contains('perfil')) {
        switchTab(4);
        return true;
      }

      if (rotaNorm.contains('ponto')) {
        switchTab(5);
        return true;
      }

      if (rotaNorm.contains('interacao')) {
        switchTab(2);
        return true;
      }
    } catch (e, st) {
      debugPrint('NotificationActionNavigator: $e\n$st');
    }

    return false;
  }
}
