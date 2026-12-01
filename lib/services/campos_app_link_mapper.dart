import 'package:flutter/foundation.dart';

/// Converte URIs `camposapp://...` em `acao` com `tipo: navegar` para
/// [NotificationActionNavigator], alinhado às rotas já suportadas.
class CamposAppLinkMapper {
  CamposAppLinkMapper._();

  static Map<String, dynamic> _nav(String rota, [Map<String, dynamic>? p]) => {
        'tipo': 'navegar',
        'rota': rota,
        if (p != null) 'parametros': p,
      };

  /// Devolve `null` se o esquema não for [camposapp] ou o caminho for desconhecido.
  static Map<String, dynamic>? uriToAcao(Uri uri) {
    if (uri.scheme.toLowerCase() != 'camposapp') return null;

    final segs = <String>[];
    if (uri.host.isNotEmpty) {
      segs.add(uri.host);
    }
    for (final p in uri.pathSegments) {
      if (p.isEmpty) continue;
      segs.add(p);
    }
    if (segs.isEmpty) return null;

    final lower = segs.map((s) => s.toLowerCase()).toList();
    int? segId(int i) => i < lower.length ? int.tryParse(lower[i]) : null;
    int? firstIntAfter(int start) {
      for (var j = start; j < lower.length; j++) {
        final t = int.tryParse(lower[j]);
        if (t != null) return t;
      }
      return null;
    }

    final a0 = lower[0];

    switch (a0) {
      case 'quiz':
        final id = segId(1);
        if (id == null) return _nav('/interacao');
        return _nav('/quiz/$id', {'quiz_id': id});
      case 'feedback':
        final id = segId(1);
        if (id == null) return _nav('/interacao');
        return _nav('/feedback/$id', {'feedback_id': id});
      case 'desafio':
        if (lower.length > 1 && lower[1] == 'grupo') {
          final cid = firstIntAfter(2) ?? firstIntAfter(1);
          if (cid != null) {
            return _nav('/equipa/convite/$cid', {'convite_id': cid});
          }
          return _nav('/equipa/gestao');
        }
        final id = segId(1);
        if (id == null) return _nav('/interacao');
        return _nav('/desafio/$id', {'desafio_id': id});
      case 'formacao':
      case 'curso':
        final id = segId(1);
        if (id == null) return _nav('/cursos');
        return _nav('/formacao/$id', {'formacao_id': id});
      case 'equipa':
      case 'grupo':
      case 'convite':
        final cid = firstIntAfter(1);
        if (cid != null) {
          return _nav('/equipa/convite/$cid', {'convite_id': cid});
        }
        return _nav('/equipa/gestao');
      case 'recompensa':
      case 'loja':
      case 'store':
      case 'promocao':
        final id = segId(1);
        if (id != null) return _nav('/recompensa/$id', {'id': id});
        return _nav('/loja');
      case 'troca':
      case 'trocas':
        final id = segId(1);
        if (id != null) return _nav('/troca/$id', {'troca_id': id});
        return _nav('/troca');
      case 'wallet':
      case 'moedas':
      case 'economia':
        return _nav('/ponto');
      case 'mensagem':
      case 'mensagens':
        return _nav('/mensagem');
      case 'perfil':
        return _nav('/perfil');
      case 'pontos':
      case 'ponto':
        return _nav('/ponto');
      case 'interacao':
      case 'interacoes':
        return _nav('/interacao');
      case 'cursos':
        return _nav('/cursos');
      default:
        debugPrint('CamposAppLinkMapper: segmento não mapeado: $lower');
        return null;
    }
  }

  static Map<String, dynamic>? tryParseFromString(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final s = raw.trim();
    if (!s.toLowerCase().startsWith('camposapp:')) return null;
    final uri = Uri.tryParse(s);
    if (uri == null) return null;
    return uriToAcao(uri);
  }
}
