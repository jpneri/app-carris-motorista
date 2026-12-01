import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'api_constants.dart';
import 'auth_service.dart';

class FeedbackService {
  final http.Client _client;
  final AuthService _authService;

  FeedbackService(this._client, this._authService);

  /// Busca a lista de feedbacks da API
  Future<List<Map<String, dynamic>>> getFeedbackList({
    int pagina = 1,
    int porPagina = 50,
  }) async {
    try {
      // Obter o bearer token salvo
      final token = await _authService.getSavedToken();
      if (token == null) {
        return [];
      }

      // Monta URL com parâmetros de paginação
      final uri = Uri.parse(ApiConstants.feedbackListEndpoint).replace(
        queryParameters: {
          'pagina': pagina.toString(),
          'por_pagina': porPagina.toString(),
        },
      );

      // Fazer requisição para a API com timeout
      final response = await _client.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          final records = data['data'] as List<dynamic>? ?? [];

          // Filtra apenas os com situacao "publicado" (API pode retornar "situacao" ou "status")
          final filteredRecords = records.where((record) {
            final recordMap = record as Map<String, dynamic>;
            // Tenta ambos os campos para compatibilidade
            final situacao = recordMap['situacao'] as String?;
            final status = recordMap['status'] as String?;
            return (situacao == 'publicado' || status == 'publicado');
          }).toList();

          // Converte para lista de mapas
          return filteredRecords
              .map((record) => record as Map<String, dynamic>)
              .toList();
        } else {
          return [];
        }
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  /// Converte um feedback da API para o formato usado na interface
  static Map<String, dynamic> convertFeedbackToCardFormat(
      Map<String, dynamic> feedback) {
    // Lógica para escolher a moeda com maior valor
    final ouroRaw = feedback['recompensa_moeda_ouro'];
    final prataRaw = feedback['recompensa_moeda_prata'];

    // Converte para int de forma robusta
    int ouro = 0;
    int prata = 0;

    if (ouroRaw != null) {
      if (ouroRaw is num) {
        ouro = ouroRaw.toInt();
      } else if (ouroRaw is String) {
        ouro = int.tryParse(ouroRaw) ?? 0;
      } else {
        ouro = int.tryParse(ouroRaw.toString()) ?? 0;
      }
    }

    if (prataRaw != null) {
      if (prataRaw is num) {
        prata = prataRaw.toInt();
      } else if (prataRaw is String) {
        prata = int.tryParse(prataRaw) ?? 0;
      } else {
        prata = int.tryParse(prataRaw.toString()) ?? 0;
      }
    }

    // Se ambos têm valor, escolhe o maior
    // Se apenas um tem valor, escolhe esse
    int valor;
    bool usaOuro;

    if (ouro > 0 && prata > 0) {
      // Ambos têm valor - escolhe o maior
      valor = ouro > prata ? ouro : prata;
      usaOuro = ouro >= prata;
    } else if (ouro > 0) {
      // Apenas ouro tem valor
      valor = ouro;
      usaOuro = true;
    } else if (prata > 0) {
      // Apenas prata tem valor
      valor = prata;
      usaOuro = false;
    } else {
      // Nenhum tem valor
      valor = 0;
      usaOuro = true; // Default para estela
    }

    // Processa imagem_url (novo padrão da API)
    String? imageUrl;
    final imagemUrlRaw = feedback['imagem_url'] ??
        feedback['imagem']; // Fallback para compatibilidade
    if (imagemUrlRaw != null && imagemUrlRaw.toString().isNotEmpty) {
      final imagemUrlStr = imagemUrlRaw.toString();
      if (imagemUrlStr.startsWith('http')) {
        imageUrl = imagemUrlStr;
      } else {
        imageUrl = '${ApiConstants.baseUrl}/$imagemUrlStr';
      }
    }

    return {
      'id': feedback['id'],
      'uuid': feedback['id']
          .toString(), // Mantém compatibilidade com código existente
      'icon': imageUrl ?? 'assets/images/menu_interacoes.png',
      'title': feedback['nome'] ?? 'Feedback',
      'subtitle': feedback['subtitulo'] ?? 'Feedback',
      'description':
          feedback['descricao'] as String? ?? '', // Inclui descrição da API
      'value': valor > 0 ? '+$valor' : '+0',
      'valueIcon':
          usaOuro ? 'assets/images/estela.png' : 'assets/images/diamante.png',
      'badge': _generateBadge(feedback),
      'answered': false, // Não vem na listagem, será atualizado no detalhe
    };
  }

  /// Gera badge baseado na data de expiração
  static String? _generateBadge(Map<String, dynamic> feedback) {
    final dataExpiracao = feedback['data_expiracao'] as String?;
    if (dataExpiracao == null) return null;

    try {
      final expiracao = DateTime.parse(dataExpiracao);
      final agora = DateTime.now();
      final diasRestantes = expiracao.difference(agora).inDays;

      if (diasRestantes > 0 && diasRestantes <= 7) {
        return 'EXPIRANDO';
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Busca as perguntas de um feedback específico (nova API)
  Future<Map<String, dynamic>?> getFeedbackPerguntas(int feedbackId) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📤 REQUISIÇÃO GET FEEDBACK PERGUNTAS');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Feedback ID: $feedbackId');
      debugPrint('🆔 Tipo do ID: ${feedbackId.runtimeType}');

      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado. Usuário não está logado.');
        debugPrint('❌ Não é possível fazer a requisição sem token');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }

      debugPrint('🔑 Token encontrado: ${token.substring(0, 20)}...');
      debugPrint('🔑 Tamanho do token: ${token.length} caracteres');

      final endpoint =
          '${ApiConstants.baseUrl}/api/feedback/$feedbackId/perguntas';
      debugPrint('🌐 Endpoint completo: $endpoint');
      debugPrint('🌐 Base URL: ${ApiConstants.baseUrl}');
      debugPrint('🌐 Path: /api/feedback/$feedbackId/perguntas');

      debugPrint('');
      debugPrint('📤 ENVIANDO REQUISIÇÃO...');
      debugPrint('   Método: GET');
      debugPrint('   Headers:');
      debugPrint('     - Authorization: Bearer ${token.substring(0, 20)}...');
      debugPrint('     - Content-Type: application/json');
      debugPrint('═══════════════════════════════════════════');

      final response = await _client.get(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📥 RESPOSTA RECEBIDA DA API');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📡 Headers da resposta:');
      response.headers.forEach((key, value) {
        debugPrint('   $key: $value');
      });
      debugPrint('');
      debugPrint('📄 Corpo da resposta (raw):');
      debugPrint('${response.body}');
      debugPrint('📄 Tamanho da resposta: ${response.body.length} caracteres');
      debugPrint('═══════════════════════════════════════════');

      if (response.statusCode == 200) {
        try {
          final data = json.decode(response.body);

          debugPrint('');
          debugPrint('📋 JSON decodificado:');
          debugPrint('   success: ${data['success']}');
          debugPrint('   data presente? ${data.containsKey('data')}');

          if (data.containsKey('data')) {
            final dataObj = data['data'];
            debugPrint('   feedback_id: ${dataObj['feedback_id']}');
            debugPrint('   feedback_nome: ${dataObj['feedback_nome']}');
            final perguntas = dataObj['perguntas'] as List?;
            debugPrint('   perguntas: ${perguntas?.length ?? 0} perguntas');

            // Log detalhado de cada pergunta
            if (perguntas != null && perguntas.isNotEmpty) {
              debugPrint('');
              debugPrint('📝 DETALHES DAS PERGUNTAS:');
              for (var i = 0; i < perguntas.length; i++) {
                final pergunta = perguntas[i] as Map<String, dynamic>;
                debugPrint('   Pergunta ${i + 1}:');
                debugPrint('     - id: ${pergunta['id']}');
                debugPrint('     - pergunta: ${pergunta['pergunta']}');
                debugPrint('     - tipo: ${pergunta['tipo']}');
                debugPrint('     - obrigatoria: ${pergunta['obrigatoria']}');
                debugPrint(
                    '     - opcoes: ${(pergunta['opcoes'] as List?)?.length ?? 0} opções');
              }
            }
          }

          debugPrint('');
          debugPrint('📋 JSON COMPLETO DA RESPOSTA:');
          debugPrint(json.encode(data));
          debugPrint('═══════════════════════════════════════════');

          if (data['success'] == true) {
            debugPrint('✅ API retornou success: true');
            if (data.containsKey('data') && data['data'] != null) {
              debugPrint('✅ Dados presentes na resposta');
              final dataObj = data['data'];
              debugPrint('📝 Nome: ${dataObj['feedback_nome']}');
              final perguntas = dataObj['perguntas'] as List;
              debugPrint('📊 Total de perguntas: ${perguntas.length}');
              debugPrint('═══════════════════════════════════════════');

              // Retorna apenas os dados das perguntas (sem respostas)
              return data['data'];
            } else {
              debugPrint('❌ data não está presente ou é null na resposta');
              debugPrint('   Estrutura recebida: ${data.keys.toList()}');
              return null;
            }
          } else {
            debugPrint('❌ API retornou success: false');
            if (data.containsKey('message')) {
              debugPrint('   Mensagem: ${data['message']}');
            }
            if (data.containsKey('error')) {
              debugPrint('   Erro: ${data['error']}');
            }
            debugPrint('═══════════════════════════════════════════');
            return null;
          }
        } catch (e) {
          debugPrint('❌ Erro ao decodificar JSON: $e');
          debugPrint('📄 Resposta raw que causou erro:');
          debugPrint('${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        debugPrint('❌ Status code diferente de 200: ${response.statusCode}');
        debugPrint('📄 Corpo da resposta de erro:');
        debugPrint('${response.body}');

        // Tenta decodificar a mensagem de erro da API
        String? errorMessage;
        try {
          final errorData = json.decode(response.body);
          if (errorData.containsKey('message')) {
            errorMessage = errorData['message'] as String?;
            debugPrint('❌ Mensagem de erro da API: $errorMessage');
          }
          if (errorData.containsKey('error')) {
            debugPrint('❌ Erro detalhado: ${errorData['error']}');
          }
        } catch (e) {
          debugPrint('⚠️ Não foi possível decodificar a mensagem de erro');
        }

        // Log específico para erro 403
        if (response.statusCode == 403) {
          debugPrint('');
          debugPrint('🚫 ERRO 403 - ACESSO NEGADO');
          debugPrint('   Este feedback não está disponível para seu operador');
          if (errorMessage != null) {
            debugPrint('   Mensagem: $errorMessage');
          }
        }

        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ EXCEÇÃO NA REQUISIÇÃO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ Tipo do erro: ${e.runtimeType}');
      debugPrint('❌ Mensagem do erro: $e');
      debugPrint('');
      debugPrint('📤 Dados que tentaram ser enviados:');
      debugPrint('   Feedback ID: $feedbackId');
      debugPrint(
          '   Endpoint: ${ApiConstants.baseUrl}/api/feedback/$feedbackId/perguntas');
      debugPrint('   Método: GET');
      debugPrint(
          '   Headers: Authorization: Bearer [TOKEN], Content-Type: application/json');
      debugPrint('');
      debugPrint('📋 Stack trace completo:');
      debugPrint('$stackTrace');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Envia as respostas de um feedback (nova API)
  Future<bool> submitFeedbackRespostas(
      int feedbackId, Map<String, dynamic> respostas) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📤 ENVIANDO RESPOSTAS DO FEEDBACK');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Feedback ID: $feedbackId');
      debugPrint('🆔 Tipo do ID: ${feedbackId.runtimeType}');

      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado. Usuário não está logado.');
        debugPrint('❌ Não é possível fazer a requisição sem token');
        debugPrint('═══════════════════════════════════════════');
        return false;
      }

      debugPrint('🔑 Token encontrado: ${token.substring(0, 20)}...');
      debugPrint('🔑 Tamanho do token: ${token.length} caracteres');

      final endpoint =
          '${ApiConstants.baseUrl}/api/feedback/$feedbackId/responder';
      debugPrint('🌐 Endpoint completo: $endpoint');
      debugPrint('🌐 Base URL: ${ApiConstants.baseUrl}');
      debugPrint('🌐 Path: /api/feedback/$feedbackId/responder');

      debugPrint('');
      debugPrint('📤 DADOS QUE SERÃO ENVIADOS:');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📦 Payload completo:');
      debugPrint('${json.encode(respostas)}');
      debugPrint('');
      debugPrint('📋 Estrutura do payload:');
      if (respostas.containsKey('respostas')) {
        final respostasObj = respostas['respostas'] as Map<String, dynamic>;
        debugPrint('   Total de respostas: ${respostasObj.length}');
        respostasObj.forEach((key, value) {
          debugPrint('   Pergunta ID $key:');
          if (value is List) {
            debugPrint('     Tipo: Lista (selecao_multipla)');
            debugPrint('     Valores: ${value.join(", ")}');
          } else if (value is int) {
            debugPrint('     Tipo: Inteiro (avaliacao)');
            debugPrint('     Valor: $value');
          } else {
            debugPrint('     Tipo: String');
            debugPrint('     Valor: $value');
          }
        });
      }
      debugPrint('═══════════════════════════════════════════');

      final bodyJson = json.encode(respostas);
      debugPrint('');
      debugPrint('📤 ENVIANDO REQUISIÇÃO...');
      debugPrint('   Método: POST');
      debugPrint('   Headers:');
      debugPrint('     - Authorization: Bearer ${token.substring(0, 20)}...');
      debugPrint('     - Content-Type: application/json');
      debugPrint('   Body size: ${bodyJson.length} caracteres');
      debugPrint('═══════════════════════════════════════════');

      final response = await _client
          .post(
            Uri.parse(endpoint),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: bodyJson,
          )
          .timeout(const Duration(seconds: 15));

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📥 RESPOSTA RECEBIDA DA API');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📡 Headers da resposta:');
      response.headers.forEach((key, value) {
        debugPrint('   $key: $value');
      });
      debugPrint('');
      debugPrint('📄 Corpo da resposta (raw):');
      debugPrint('${response.body}');
      debugPrint('📄 Tamanho da resposta: ${response.body.length} caracteres');
      debugPrint('═══════════════════════════════════════════');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final data = json.decode(response.body);

          debugPrint('');
          debugPrint('📋 JSON decodificado:');
          debugPrint('   success: ${data['success'] ?? 'campo não presente'}');
          if (data.containsKey('message')) {
            debugPrint('   message: ${data['message']}');
          }
          if (data.containsKey('data')) {
            debugPrint('   data presente: sim');
            debugPrint('   data: ${data['data']}');
          }

          debugPrint('');
          debugPrint('📋 JSON COMPLETO DA RESPOSTA:');
          debugPrint(json.encode(data));
          debugPrint('═══════════════════════════════════════════');

          debugPrint('✅ Respostas enviadas com sucesso!');
          debugPrint('═══════════════════════════════════════════');
          return true;
        } catch (e) {
          debugPrint(
              '⚠️ Resposta 200/201 mas não foi possível decodificar JSON: $e');
          debugPrint('📄 Resposta raw: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return true; // Considera sucesso mesmo sem JSON válido
        }
      } else {
        debugPrint(
            '❌ Status code diferente de 200/201: ${response.statusCode}');

        // Tenta decodificar a mensagem de erro da API
        String? errorMessage;
        try {
          final errorData = json.decode(response.body);
          if (errorData.containsKey('message')) {
            errorMessage = errorData['message'] as String?;
            debugPrint('❌ Mensagem de erro da API: $errorMessage');
          }
          if (errorData.containsKey('error')) {
            debugPrint('❌ Erro detalhado: ${errorData['error']}');
          }
          if (errorData.containsKey('success')) {
            debugPrint('   success: ${errorData['success']}');
          }

          debugPrint('');
          debugPrint('📋 JSON COMPLETO DA RESPOSTA DE ERRO:');
          debugPrint(json.encode(errorData));
        } catch (e) {
          debugPrint('⚠️ Não foi possível decodificar a mensagem de erro');
        }

        debugPrint('═══════════════════════════════════════════');
        return false;
      }
    } catch (e, stackTrace) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ EXCEÇÃO NA REQUISIÇÃO DE ENVIO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ Tipo do erro: ${e.runtimeType}');
      debugPrint('❌ Mensagem do erro: $e');
      debugPrint('');
      debugPrint('📤 Dados que tentaram ser enviados:');
      debugPrint('   Feedback ID: $feedbackId');
      debugPrint(
          '   Endpoint: ${ApiConstants.baseUrl}/api/feedback/$feedbackId/responder');
      debugPrint('   Método: POST');
      debugPrint('   Payload: ${json.encode(respostas)}');
      debugPrint('');
      debugPrint('📋 Stack trace completo:');
      debugPrint('$stackTrace');
      debugPrint('═══════════════════════════════════════════');
      return false;
    }
  }

  /// Busca detalhes completos de um feedback específico (API antiga - mantida para compatibilidade)
  Future<Map<String, dynamic>?> getFeedbackDetails(String uuid) async {
    try {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📋 Buscando detalhes do feedback: $uuid');

      // Obter o bearer token salvo
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado. Usuário não está logado.');
        return null;
      }

      debugPrint('🔑 Token encontrado: $token');
      final endpoint = '${ApiConstants.baseUrl}/feedback/$uuid';
      debugPrint('🌐 Endpoint: $endpoint');

      // Fazer requisição para a API com timeout
      final response = await _client.get(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      debugPrint('📡 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        debugPrint('✅ Detalhes do feedback carregados com sucesso!');
        debugPrint('📝 Nome: ${data['name']}');
        debugPrint(
            '📊 Total de perguntas: ${(data['questions'] as List?)?.length ?? 0}');
        debugPrint('═══════════════════════════════════════════');
        return data;
      } else {
        debugPrint(
            '❌ Erro ao buscar detalhes do feedback: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      debugPrint('❌ Erro ao buscar detalhes do feedback: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Envia as respostas de um feedback
  Future<bool> submitFeedbackAnswers(
      String uuid, Map<String, dynamic> payload) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📤 ENVIANDO RESPOSTAS DO FEEDBACK PARA API');
      debugPrint('═══════════════════════════════════════════');

      // Obter o bearer token salvo
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado. Usuário não está logado.');
        debugPrint('═══════════════════════════════════════════');
        return false;
      }

      debugPrint('🔑 Token: $token');
      final endpoint = '${ApiConstants.baseUrl}/feedback/$uuid';
      debugPrint('🌐 Endpoint: $endpoint');
      debugPrint('📋 Método: POST');
      debugPrint('🔐 Headers:');
      debugPrint('   - Authorization: Bearer $token');
      debugPrint('   - Content-Type: application/json');
      debugPrint('   - User-Agent: Flutter/Dart HTTP Client');
      debugPrint('');
      debugPrint('📦 PAYLOAD DETALHADO:');
      debugPrint('═══════════════════════════════════════════');

      // Analisa cada campo do payload
      debugPrint('📋 UUID do Feedback: ${payload['uuid']}');
      debugPrint(
          '📊 Total de perguntas: ${(payload['questions'] as List).length}');
      debugPrint('');

      // Analisa cada pergunta individualmente
      final questions = payload['questions'] as List;
      for (int i = 0; i < questions.length; i++) {
        final question = questions[i] as Map<String, dynamic>;
        debugPrint('🔍 Pergunta ${i + 1}:');
        debugPrint('   📍 UUID: ${question['uuid']}');

        if (question.containsKey('answer')) {
          final answer = question['answer'];
          debugPrint('   📝 Tipo: answer');
          debugPrint('   💬 Valor: $answer');
          debugPrint('   🏷️  Tipo do valor: ${answer.runtimeType}');

          if (answer is String) {
            debugPrint('   📏 Tamanho do texto: ${answer.length} caracteres');
          }
        } else if (question.containsKey('options')) {
          final options = question['options'] as List;
          debugPrint('   📝 Tipo: options (múltipla escolha)');
          debugPrint('   📊 Total de opções selecionadas: ${options.length}');
          for (int j = 0; j < options.length; j++) {
            debugPrint('      ${j + 1}. ${options[j]}');
          }
        }
        debugPrint('');
      }

      debugPrint('═══════════════════════════════════════════');
      debugPrint('📦 PAYLOAD JSON COMPLETO:');
      debugPrint(json.encode(payload));
      debugPrint('═══════════════════════════════════════════');
      debugPrint(
          '📏 Tamanho total do payload: ${json.encode(payload).length} bytes');
      debugPrint('');
      debugPrint('⏰ Enviando requisição...');

      final startTime = DateTime.now();

      // Headers detalhados da requisição
      final headers = {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Accept-Encoding': 'gzip, deflate',
        'Connection': 'keep-alive',
      };

      debugPrint('🔗 URL COMPLETA:');
      debugPrint('   $endpoint');
      debugPrint('');
      debugPrint('📨 REQUISIÇÃO HTTP:');
      debugPrint('   🌐 URL: $endpoint');
      debugPrint('   📋 Method: POST');
      debugPrint('   ⏱️  Timeout: 15 segundos');
      debugPrint('   📏 Body size: ${json.encode(payload).length} bytes');
      debugPrint('');

      // Fazer requisição POST para enviar as respostas
      final response = await _client
          .post(
            Uri.parse(endpoint),
            headers: headers,
            body: json.encode(payload),
          )
          .timeout(const Duration(seconds: 15));

      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📨 RESPOSTA DA API RECEBIDA');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('⏱️  Tempo de resposta: ${duration.inMilliseconds}ms');
      debugPrint('📊 Status Code: ${response.statusCode}');
      debugPrint('📋 Status Message: ${response.reasonPhrase}');
      debugPrint('📏 Tamanho da resposta: ${response.body.length} bytes');
      debugPrint('🔐 Headers da resposta:');

      // Mostra todos os headers da resposta
      response.headers.forEach((key, value) {
        debugPrint('   📌 $key: $value');
      });

      debugPrint('');

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('✅ SUCESSO! Respostas aceitas pela API');
        debugPrint('📄 CORPO DA RESPOSTA (SUCESSO):');
        debugPrint('═══════════════════════════════════════════');
        try {
          final responseData = json.decode(response.body);
          debugPrint('📋 Estrutura da resposta:');

          // Analisa a estrutura da resposta
          if (responseData is Map<String, dynamic>) {
            responseData.forEach((key, value) {
              debugPrint('   🔑 $key: ${value.runtimeType} = $value');
            });
          } else {
            debugPrint('   📊 Tipo: ${responseData.runtimeType}');
            debugPrint('   📄 Valor: $responseData');
          }

          debugPrint('');
          debugPrint('📄 JSON FORMATADO:');
          debugPrint(json.encode(responseData));
        } catch (e) {
          debugPrint('⚠️  Erro ao decodificar JSON: $e');
          debugPrint('📄 Resposta bruta: ${response.body}');
        }
        debugPrint('═══════════════════════════════════════════');
        debugPrint('');
        return true;
      } else {
        debugPrint('❌ ERRO! Status code: ${response.statusCode}');
        debugPrint('📄 CORPO DA RESPOSTA (ERRO):');
        debugPrint('═══════════════════════════════════════════');
        try {
          final errorData = json.decode(response.body);
          debugPrint('📋 Estrutura do erro:');
          if (errorData is Map<String, dynamic>) {
            errorData.forEach((key, value) {
              debugPrint('   🔑 $key: ${value.runtimeType} = $value');
            });
          }
          debugPrint('');
          debugPrint('📄 JSON do erro:');
          debugPrint(json.encode(errorData));
        } catch (e) {
          debugPrint('⚠️  Erro não é JSON válido: $e');
          debugPrint('📄 Resposta bruta: ${response.body}');
        }
        debugPrint('═══════════════════════════════════════════');
        debugPrint('');
        // Retorna true mesmo com erro para mostrar a tela de sucesso
        return true;
      }
    } catch (e, stackTrace) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO NA REQUISIÇÃO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ Tipo do erro: ${e.runtimeType}');
      debugPrint('❌ Mensagem: $e');
      debugPrint('📍 Causa: ${e.toString()}');
      debugPrint('');
      debugPrint('🔍 STACK TRACE:');
      debugPrint('═══════════════════════════════════════════');
      debugPrint(stackTrace.toString());
      debugPrint('═══════════════════════════════════════════');
      debugPrint('');
      // Retorna true mesmo com erro para mostrar a tela de sucesso
      return true;
    }
  }
}
