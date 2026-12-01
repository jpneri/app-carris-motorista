import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'api_constants.dart';
import 'auth_service.dart';

/// Metadados de paginação em `GET /api/notificacoes` (`data.paginacao`).
class NotificacoesPaginacao {
  final int paginaAtual;
  final int porPagina;
  final int totalPaginas;

  const NotificacoesPaginacao({
    required this.paginaAtual,
    required this.porPagina,
    required this.totalPaginas,
  });

  /// `null` quando a API não envia objeto `paginacao`.
  static NotificacoesPaginacao? tryParse(Map<String, dynamic>? data) {
    if (data == null) return null;
    final p = data['paginacao'];
    if (p is! Map<String, dynamic>) return null;
    int? asInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return null;
    }

    final pa = asInt(p['pagina_atual']);
    final pp = asInt(p['por_pagina']);
    final tp = asInt(p['total_paginas']);
    if (pa == null || pp == null || tp == null) return null;
    return NotificacoesPaginacao(
      paginaAtual: pa,
      porPagina: pp,
      totalPaginas: tp,
    );
  }

  bool get temMaisPaginas => paginaAtual < totalPaginas;
}

class NotificacoesService {
  final http.Client _client;
  final AuthService _authService;

  NotificacoesService(this._client, this._authService);

  /// Busca a lista de notificações do usuário
  /// [pagina] - Número da página (padrão: 1)
  /// [porPagina] - Itens por página (padrão: 20)
  /// [lida] - Filtro por status: true (lidas), false (não lidas) ou null (todas)
  /// [tipo] - Filtro por tipo (quiz, promocao, pontos, desafio, curso, troca, etc.)
  Future<Map<String, dynamic>?> getNotificacoes({
    int pagina = 1,
    int porPagina = 20,
    bool? lida,
    String? tipo,
  }) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🔔 BUSCANDO NOTIFICAÇÕES');
      debugPrint('═══════════════════════════════════════════');

      final accessToken = await _authService.getSavedToken();
      if (accessToken == null || accessToken.isEmpty) {
        debugPrint('❌ Token não encontrado. Usuário não está logado.');
        return null;
      }

      debugPrint('✅ Token encontrado: ${accessToken.substring(0, 20)}...');

      final baseUri = Uri.parse(ApiConstants.notificacoesEndpoint);
      final queryParams = <String, String>{
        'pagina': pagina.toString(),
        'por_pagina': porPagina.toString(),
      };

      if (lida != null) {
        queryParams['lida'] = lida.toString();
      }

      if (tipo != null && tipo.isNotEmpty) {
        queryParams['tipo'] = tipo;
      }

      final uri = baseUri.replace(queryParameters: queryParams);

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

      debugPrint('🌐 Endpoint: ${uri.toString()}');
      debugPrint('📋 Método: GET');
      debugPrint('🔐 Headers:');
      debugPrint('   - Authorization: Bearer ${accessToken.substring(0, 20)}...');
      debugPrint('   - Accept: application/json');
      debugPrint('📋 Parâmetros:');
      uri.queryParameters.forEach((key, value) {
        debugPrint('   - $key: $value');
      });
      debugPrint('⏰ Enviando requisição...');

      final startTime = DateTime.now();
      final response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      debugPrint('⏱️  Tempo de resposta: ${duration.inMilliseconds}ms');
      debugPrint('📊 Status Code: ${response.statusCode}');
      debugPrint('📄 Response Body (Preview): ${response.body.length > 500 ? response.body.substring(0, 500) + '...' : response.body}');

      if (response.statusCode == 200) {
        try {
          final responseData = json.decode(response.body) as Map<String, dynamic>;

          if (responseData['success'] == true) {
            debugPrint('✅ Notificações obtidas com sucesso!');
            final data = responseData['data'] as Map<String, dynamic>;
            final notificacoes = data['notificacoes'] as List? ?? [];
            debugPrint('📊 Total de notificações: ${notificacoes.length}');
            debugPrint('📊 Total geral: ${data['total'] ?? 0}');
            debugPrint('📊 Não lidas: ${data['nao_lidas'] ?? 0}');
            return responseData;
          } else {
            debugPrint('⚠️  Resposta não indica sucesso');
            debugPrint('📄 Resposta: ${response.body}');
            return null;
          }
        } catch (parseError, stackTrace) {
          debugPrint('⚠️  Erro ao decodificar JSON: $parseError');
          debugPrint('📄 Resposta bruta: ${response.body}');
          debugPrint('🔍 Stack Trace: $stackTrace');
          return null;
        }
      } else {
        debugPrint('❌ ERRO! Status code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('❌ ERRO AO BUSCAR NOTIFICAÇÕES');
      debugPrint('❌ Tipo: ${e.runtimeType}');
      debugPrint('❌ Mensagem: $e');
      debugPrint('🔍 Stack Trace: $stackTrace');
      return null;
    }
  }

  /// `GET /api/notificacoes/{id}` — detalhe de uma notificação.
  Future<Map<String, dynamic>?> getNotificacaoPorId(int id) async {
    try {
      final accessToken = await _authService.getSavedToken();
      if (accessToken == null || accessToken.isEmpty) {
        return null;
      }

      final url = '${ApiConstants.notificacoesEndpoint}/$id';
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

      final response = await _client
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body) as Map<String, dynamic>;
        if (responseData['success'] == true) {
          return responseData;
        }
      }
      return null;
    } catch (e) {
      debugPrint('⚠️ Erro getNotificacaoPorId: $e');
      return null;
    }
  }

  /// Obtém o contador de notificações não lidas
  Future<int?> getContadorNaoLidas() async {
    try {
      final accessToken = await _authService.getSavedToken();
      if (accessToken == null || accessToken.isEmpty) {
        return null;
      }

      final url = ApiConstants.notificacoesContadorEndpoint;
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

      final response = await _client
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        try {
          final responseData = json.decode(response.body) as Map<String, dynamic>;
          if (responseData['success'] == true) {
            final data = responseData['data'] as Map<String, dynamic>;
            return data['nao_lidas'] as int? ?? 0;
          }
        } catch (e) {
          debugPrint('⚠️  Erro ao decodificar contador: $e');
        }
      }
      return null;
    } catch (e) {
      debugPrint('⚠️  Erro ao buscar contador: $e');
      return null;
    }
  }

  /// Marca uma notificação como lida
  Future<bool> marcarComoLida(int id) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('✅ MARCANDO NOTIFICAÇÃO COMO LIDA');
      debugPrint('═══════════════════════════════════════════');

      final accessToken = await _authService.getSavedToken();
      if (accessToken == null || accessToken.isEmpty) {
        debugPrint('❌ Token não encontrado.');
        return false;
      }

      final url = '${ApiConstants.notificacoesEndpoint}/$id/ler';
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

      debugPrint('🌐 Endpoint: $url');
      debugPrint('📋 Método: PUT');
      debugPrint('📋 ID: $id');

      final response = await _client
          .put(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 10));

      debugPrint('📊 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        try {
          final responseData = json.decode(response.body) as Map<String, dynamic>;
          if (responseData['success'] == true) {
            debugPrint('✅ Notificação marcada como lida!');
            return true;
          }
        } catch (e) {
          debugPrint('⚠️  Erro ao decodificar resposta: $e');
        }
      }
      return false;
    } catch (e) {
      debugPrint('❌ Erro ao marcar como lida: $e');
      return false;
    }
  }

  /// Marca múltiplas notificações como lidas
  Future<bool> marcarVariasComoLidas(List<int> ids) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('✅ MARCANDO MÚLTIPLAS NOTIFICAÇÕES COMO LIDAS');
      debugPrint('═══════════════════════════════════════════');

      final accessToken = await _authService.getSavedToken();
      if (accessToken == null || accessToken.isEmpty) {
        debugPrint('❌ Token não encontrado.');
        return false;
      }

      final url = '${ApiConstants.notificacoesEndpoint}/ler-varias';
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

      final payload = {'ids': ids};

      debugPrint('🌐 Endpoint: $url');
      debugPrint('📋 Método: PUT');
      debugPrint('📋 IDs: $ids');

      final response = await _client
          .put(
            Uri.parse(url),
            headers: headers,
            body: json.encode(payload),
          )
          .timeout(const Duration(seconds: 10));

      debugPrint('📊 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        try {
          final responseData = json.decode(response.body) as Map<String, dynamic>;
          if (responseData['success'] == true) {
            debugPrint('✅ ${ids.length} notificação(ões) marcada(s) como lida(s)!');
            return true;
          }
        } catch (e) {
          debugPrint('⚠️  Erro ao decodificar resposta: $e');
        }
      }
      return false;
    } catch (e) {
      debugPrint('❌ Erro ao marcar várias como lidas: $e');
      return false;
    }
  }

  /// Deleta uma notificação
  Future<bool> deletarNotificacao(int id) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🗑️  DELETANDO NOTIFICAÇÃO');
      debugPrint('═══════════════════════════════════════════');

      final accessToken = await _authService.getSavedToken();
      if (accessToken == null || accessToken.isEmpty) {
        debugPrint('❌ Token não encontrado.');
        return false;
      }

      final url = '${ApiConstants.notificacoesEndpoint}/$id';
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

      debugPrint('🌐 Endpoint: $url');
      debugPrint('📋 Método: DELETE');
      debugPrint('📋 ID: $id');

      final response = await _client
          .delete(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 10));

      debugPrint('📊 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        try {
          final responseData = json.decode(response.body) as Map<String, dynamic>;
          if (responseData['success'] == true) {
            debugPrint('✅ Notificação deletada com sucesso!');
            return true;
          }
        } catch (e) {
          debugPrint('⚠️  Erro ao decodificar resposta: $e');
        }
      }
      return false;
    } catch (e) {
      debugPrint('❌ Erro ao deletar notificação: $e');
      return false;
    }
  }

  /// Deleta múltiplas notificações
  Future<bool> deletarVariasNotificacoes(List<int> ids) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🗑️  DELETANDO MÚLTIPLAS NOTIFICAÇÕES');
      debugPrint('═══════════════════════════════════════════');

      final accessToken = await _authService.getSavedToken();
      if (accessToken == null || accessToken.isEmpty) {
        debugPrint('❌ Token não encontrado.');
        return false;
      }

      final url = ApiConstants.notificacoesEndpoint;
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

      final payload = {'ids': ids};

      debugPrint('🌐 Endpoint: $url');
      debugPrint('📋 Método: DELETE');
      debugPrint('📋 IDs: $ids');

      final response = await _client
          .delete(
            Uri.parse(url),
            headers: headers,
            body: json.encode(payload),
          )
          .timeout(const Duration(seconds: 10));

      debugPrint('📊 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        try {
          final responseData = json.decode(response.body) as Map<String, dynamic>;
          if (responseData['success'] == true) {
            debugPrint('✅ ${ids.length} notificação(ões) deletada(s)!');
            return true;
          }
        } catch (e) {
          debugPrint('⚠️  Erro ao decodificar resposta: $e');
        }
      }
      return false;
    } catch (e) {
      debugPrint('❌ Erro ao deletar várias notificações: $e');
      return false;
    }
  }
}



















