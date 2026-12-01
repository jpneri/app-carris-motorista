import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'api_constants.dart';
import 'auth_service.dart';
import '../services/auth_state_service.dart';

class FormacaoService {
  final http.Client _client;
  final AuthService _authService;

  FormacaoService(this._client, this._authService);

  /// Método privado para lidar com erro 401 (não autorizado)
  Future<void> _handleUnauthorized() async {
    try {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚨 TRATANDO ERRO 401 - TOKEN INVÁLIDO/EXPIRADO');
      debugPrint('═══════════════════════════════════════════');

      await _authService.logout();
      AuthStateService.requireLogout();

      debugPrint('✅ Logout automático concluído');
      debugPrint('═══════════════════════════════════════════');
    } catch (e) {
      debugPrint('❌ Erro ao fazer logout automático: $e');
    }
  }

  /// Busca todas as categorias de formação
  Future<List<Map<String, dynamic>>> getCategorias() async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para buscar categorias');
        return [];
      }

      final response = await _client.get(
        Uri.parse(ApiConstants.formacaoCategoriasEndpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          final categorias = data['data'] as List<dynamic>? ?? [];
          return categorias.map((cat) => cat as Map<String, dynamic>).toList();
        } else {
          debugPrint('❌ API retornou success: false ao buscar categorias');
          return [];
        }
      } else if (response.statusCode == 401) {
        await _handleUnauthorized();
        return [];
      } else {
        debugPrint('❌ ERRO AO BUSCAR CATEGORIAS');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        return [];
      }
    } catch (e) {
      debugPrint('❌ ERRO AO BUSCAR CATEGORIAS');
      debugPrint('❌ Erro: $e');
      return [];
    }
  }

  /// Busca todas as formações disponíveis (não inscritas)
  Future<List<Map<String, dynamic>>> getFormacoesDisponiveis() async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para buscar formações disponíveis');
        return [];
      }

      final response = await _client.get(
        Uri.parse(ApiConstants.formacoesDisponiveisEndpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          final formacoes = data['data'] as List<dynamic>? ?? [];
          return formacoes.map((f) => f as Map<String, dynamic>).toList();
        } else {
          debugPrint(
              '❌ API retornou success: false ao buscar formações disponíveis');
          return [];
        }
      } else if (response.statusCode == 401) {
        await _handleUnauthorized();
        return [];
      } else {
        debugPrint('❌ ERRO AO BUSCAR FORMAÇÕES DISPONÍVEIS');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        return [];
      }
    } catch (e) {
      debugPrint('❌ ERRO AO BUSCAR FORMAÇÕES DISPONÍVEIS');
      debugPrint('❌ Erro: $e');
      return [];
    }
  }

  /// Busca todas as formações nas quais o usuário está inscrito (Meus Cursos)
  Future<List<Map<String, dynamic>>> getMeusCursos() async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        return [];
      }

      final response = await _client.get(
        Uri.parse(ApiConstants.formacoesMeusCursosEndpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          final cursos = data['data'] as List<dynamic>? ?? [];
          final cursosMapeados =
              cursos.map((c) => c as Map<String, dynamic>).toList();
          return cursosMapeados;
        } else {
          return [];
        }
      } else if (response.statusCode == 401) {
        await _handleUnauthorized();
        return [];
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  /// Busca os detalhes completos de uma formação (módulos, aulas, vídeos, anexos, progresso)
  Future<Map<String, dynamic>?> getFormacaoDetalhes(int formacaoId) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        return null;
      }

      final endpoint =
          '${ApiConstants.formacaoConteudoBaseEndpoint}/$formacaoId/conteudo';

      final response = await _client.get(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          return data['data'] as Map<String, dynamic>;
        } else {
          return null;
        }
      } else if (response.statusCode == 401) {
        await _handleUnauthorized();
        return null;
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  /// Inscreve o usuário em uma formação
  Future<Map<String, dynamic>?> inscreverFormacao(int formacaoId) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para inscrever em formação');
        return null;
      }

      final endpoint =
          '${ApiConstants.formacaoInscreverBaseEndpoint}/$formacaoId/inscrever';

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📝 INSCREVENDO EM FORMAÇÃO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Formação ID: $formacaoId');
      debugPrint('🌐 Endpoint: $endpoint');

      final response = await _client.post(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          debugPrint('✅ Inscrição realizada com sucesso!');
          debugPrint('📋 Dados: ${json.encode(data['data'])}');
          debugPrint('═══════════════════════════════════════════');
          return data['data'] as Map<String, dynamic>?;
        } else {
          debugPrint('❌ API retornou success: false');
          debugPrint('📄 Resposta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else if (response.statusCode == 401) {
        await _handleUnauthorized();
        return null;
      } else {
        debugPrint('❌ ERRO AO INSCREVER EM FORMAÇÃO');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      debugPrint('❌ ERRO AO INSCREVER EM FORMAÇÃO');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Marca uma aula como concluída (assistida) para o usuário autenticado
  Future<Map<String, dynamic>?> marcarAulaComoConcluida(
    int aulaId, {
    int? tempoAssistido,
  }) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para marcar aula como concluída');
        return null;
      }

      final endpoint =
          '${ApiConstants.formacaoAulaMarcarConcluidaBaseEndpoint}/$aulaId/marcar-concluida';

      // Monta o body (opcional)
      final body = <String, dynamic>{};
      if (tempoAssistido != null && tempoAssistido > 0) {
        body['tempo_assistido'] = tempoAssistido;
      }

      final bodyJson = json.encode(body);
      final headers = {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };

      // Log detalhado do que está sendo enviado
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📤 ENVIANDO - MARCAR AULA COMO CONCLUÍDA');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📋 Método: POST');
      debugPrint('🌐 Endpoint: $endpoint');
      debugPrint('🆔 Aula ID: $aulaId');
      if (tempoAssistido != null && tempoAssistido > 0) {
        debugPrint('⏱️  Tempo assistido: ${tempoAssistido}s');
      } else {
        debugPrint('⏱️  Tempo assistido: não informado');
      }
      debugPrint('📦 Body: $bodyJson');
      debugPrint('🔑 Headers:');
      debugPrint('   Authorization: Bearer ${token.substring(0, 20)}...');
      debugPrint('   Content-Type: application/json');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('');

      final response = await _client.post(
        Uri.parse(endpoint),
        headers: headers,
        body: bodyJson,
      ).timeout(const Duration(seconds: 15));

      // Log detalhado do que foi recebido
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📥 RECEBIDO - MARCAR AULA COMO CONCLUÍDA');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📄 Resposta bruta: ${response.body}');
      debugPrint('');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          debugPrint('✅ Status: Sucesso');
          debugPrint('📋 Dados recebidos:');
          final jsonEncoder = JsonEncoder.withIndent('  ');
          debugPrint(jsonEncoder.convert(data));
          
          final responseData = data['data'] as Map<String, dynamic>?;
          if (responseData != null) {
            debugPrint('');
            debugPrint('📊 Detalhes da resposta:');
            debugPrint('   aula_id: ${responseData['aula_id']}');
            debugPrint('   inscricao_id: ${responseData['inscricao_id']}');
            debugPrint('   progresso_atual: ${responseData['progresso_atual']}');
            debugPrint('   progresso_total: ${responseData['progresso_total']}');
            debugPrint('   progresso_atualizado: ${responseData['progresso_atualizado']}');
          }
          debugPrint('═══════════════════════════════════════════');
          debugPrint('');
          return responseData;
        } else {
          debugPrint('❌ Status: Erro (success: false)');
          debugPrint('📄 Mensagem: ${data['message'] ?? 'N/A'}');
          debugPrint('📋 Resposta completa:');
          final jsonEncoder = JsonEncoder.withIndent('  ');
          debugPrint(jsonEncoder.convert(data));
          debugPrint('═══════════════════════════════════════════');
          debugPrint('');
          return null;
        }
      } else if (response.statusCode == 401) {
        debugPrint('❌ Status: Erro 401 - Não autorizado');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('');
        await _handleUnauthorized();
        return null;
      } else if (response.statusCode == 404) {
        debugPrint('❌ Status: Erro 404 - Aula não encontrada');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('');
        return null;
      } else if (response.statusCode == 403) {
        debugPrint('❌ Status: Erro 403 - Não inscrito na formação');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('');
        return null;
      } else if (response.statusCode == 400) {
        debugPrint('❌ Status: Erro 400 - Erro ao processar');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('');
        return null;
      } else {
        debugPrint('❌ Status: Erro ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO EXCEÇÃO - MARCAR AULA COMO CONCLUÍDA');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ Erro: $e');
      debugPrint('📋 Stack trace: $stackTrace');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('');
      return null;
    }
  }

  /// Converte uma formação da API para o formato usado na interface
  static Map<String, dynamic> convertFormacaoToCardFormat(
      Map<String, dynamic> formacao) {
    // Função auxiliar para converter valores de forma segura para String
    String? safeString(dynamic value) {
      if (value == null) return null;
      if (value is String) return value;
      return value.toString();
    }

    // Função auxiliar para converter valores de forma segura para int
    int safeInt(dynamic value, [int defaultValue = 0]) {
      if (value == null) return defaultValue;
      if (value is int) return value;
      if (value is String) {
        return int.tryParse(value) ?? defaultValue;
      }
      return defaultValue;
    }

    // Determina qual moeda usar e o ícone
    final moedaRaw = formacao['recompensa_moeda'];
    final moeda =
        (moedaRaw != null ? moedaRaw.toString().toLowerCase() : 'prata').trim();
    // Prioriza valor_a_ganhar (novo formato da API), depois recompensa_valor (formato antigo)
    final valor =
        safeInt(formacao['valor_a_ganhar'] ?? formacao['recompensa_valor']);

    // Ícone da moeda baseado no campo recompensa_moeda
    String valueIcon;
    if (moeda == 'ouro') {
      valueIcon = 'assets/images/estela.png';
    } else {
      // Prata usa diamante.png
      valueIcon = 'assets/images/diamante.png';
    }

    // Converte imagem para URL completa se necessário
    // Prioriza imagem_url (novo formato da API), depois imagem (formato antigo)
    String? imageUrl;
    final imagemUrl = safeString(formacao['imagem_url'] ?? formacao['imagem']);
    if (imagemUrl != null && imagemUrl.isNotEmpty) {
      if (imagemUrl.startsWith('http')) {
        imageUrl = imagemUrl;
      } else {
        imageUrl = '${ApiConstants.baseUrl}/$imagemUrl';
      }
    }

    // Formata a duração: se for apenas um número, adiciona "h"
    String formatDuration(dynamic value) {
      final duracaoStr = safeString(value) ?? '';
      if (duracaoStr.isEmpty) return '';

      // Remove espaços e verifica se é apenas um número
      final trimmed = duracaoStr.trim();

      // Se já contém "h" ou "min" ou outros formatos, mantém como está
      if (trimmed.toLowerCase().contains('h') ||
          trimmed.toLowerCase().contains('min') ||
          trimmed.toLowerCase().contains(':')) {
        return trimmed;
      }

      // Se for apenas números, adiciona "h"
      if (RegExp(r'^\d+$').hasMatch(trimmed)) {
        return '$trimmed h';
      }

      return trimmed;
    }

    final duracaoFormatada = formatDuration(formacao['duracao']);

    return {
      'id': formacao['id'].toString(),
      'title': safeString(formacao['nome']) ?? '',
      'category': safeString(formacao['categoria_nome']) ?? '',
      'points': valor,
      'duration': duracaoFormatada,
      'image': imageUrl,
      'moeda': moeda,
      'nivel': safeString(formacao['nivel']),
      'descricao': safeString(formacao['descricao']),
      'instrucoes': safeString(formacao['instrucoes']),
      'data_expiracao': safeString(formacao['data_expiracao']),
      'valueIcon': valueIcon,
      // Dados originais para uso posterior
      'formacao_original': formacao,
    };
  }

  /// Busca o quiz de uma formação
  Future<Map<String, dynamic>?> getFormacaoQuiz(int formacaoId) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para buscar quiz da formação');
        return null;
      }

      final endpoint = '${ApiConstants.baseUrl}/api/formacoes/$formacaoId/quiz';

      final response = await _client.get(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['data'] as Map<String, dynamic>;
        }
      }
      return null;
    } catch (e) {
      debugPrint('❌ Erro ao buscar quiz da formação: $e');
      return null;
    }
  }

  /// Submete as respostas do quiz de uma formação
  /// Formato esperado: { "respostas": { "pergunta_id": "texto_resposta" } }
  /// Retorna a resposta completa da API incluindo success, message e data
  Future<Map<String, dynamic>?> submitFormacaoQuiz(
      int formacaoId, Map<String, dynamic> payload) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para submeter quiz');
        return null;
      }

      final endpoint =
          '${ApiConstants.baseUrl}/api/formacoes/$formacaoId/quiz/responder';

      final response = await _client.post(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode(payload),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = json.decode(response.body);
        // Retorna a resposta completa (com success, message e data)
        return data as Map<String, dynamic>?;
      }
      return null;
    } catch (e) {
      debugPrint('❌ Erro ao submeter quiz da formação: $e');
      return null;
    }
  }
}
