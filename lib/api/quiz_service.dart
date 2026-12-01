import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'api_constants.dart';
import 'auth_service.dart';

class QuizService {
  final http.Client _client;
  final AuthService _authService;

  QuizService(this._client, this._authService);

  /// Busca a lista de quizzes da API
  Future<List<Map<String, dynamic>>> getQuizList({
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
      final uri = Uri.parse(ApiConstants.quizListEndpoint).replace(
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
          
          // Filtra apenas os com situacao "publicado" (API retorna "situacao", não "status")
          final filteredRecords = records.where((record) {
            final recordMap = record as Map<String, dynamic>;
            // Tenta ambos os campos para compatibilidade
            final situacao = recordMap['situacao'] as String?;
            final status = recordMap['status'] as String?;
            return (situacao == 'publicado' || status == 'publicado');
          }).toList();

          // Converte para lista de mapas
          return filteredRecords.map((record) => record as Map<String, dynamic>).toList();
        } else {
          return [];
        }
      } else {
        // Log apenas em caso de erro
        debugPrint('═══════════════════════════════════════════');
        debugPrint('❌ ERRO AO BUSCAR QUIZZES');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return [];
      }
    } catch (e) {
      // Log apenas em caso de erro
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO BUSCAR QUIZZES');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return [];
    }
  }

  /// Converte um quiz da API para o formato usado na interface
  static Map<String, dynamic> convertQuizToCardFormat(
      Map<String, dynamic> quiz) {
    // Lógica para escolher a moeda com maior valor
    final ouroRaw = quiz['recompensa_moeda_ouro'];
    final prataRaw = quiz['recompensa_moeda_prata'];
    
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
    final imagemUrlRaw = quiz['imagem_url'];
    if (imagemUrlRaw != null && imagemUrlRaw.toString().isNotEmpty) {
      final imagemUrlStr = imagemUrlRaw.toString();
      if (imagemUrlStr.startsWith('http')) {
        imageUrl = imagemUrlStr;
      } else {
        imageUrl = '${ApiConstants.baseUrl}/$imagemUrlStr';
      }
    }
    
    return {
      'id': quiz['id'],
      'icon': imageUrl ?? 'assets/images/menu_interacoes.png',
      'title': quiz['titulo'] ?? 'Quiz',
      'subtitle': quiz['subtitulo'] ?? 
          (quiz['nivel'] != null ? 'Nível: ${quiz['nivel']}' : 'Quiz'),
      'description': quiz['descricao'] as String? ?? '', // Inclui descrição da API
      'instrucoes': quiz['instrucoes'] as String? ?? '', // Inclui instruções da API
      'value': valor > 0 ? '+$valor' : '+0',
      'valueIcon': usaOuro 
          ? 'assets/images/estela.png' 
          : 'assets/images/diamante.png',
      'badge': _generateBadge(quiz),
    };
  }

  /// Gera badge baseado na data de expiração
  /// Busca as perguntas de um quiz específico
  Future<Map<String, dynamic>?> getQuizPerguntas(int quizId) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📤 BUSCANDO PERGUNTAS DO QUIZ');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Quiz ID: $quizId');
      debugPrint('═══════════════════════════════════════════');

      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      final endpoint = '${ApiConstants.baseUrl}/api/quiz/$quizId/perguntas';
      debugPrint('🌐 Endpoint: $endpoint');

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
      debugPrint('📥 O QUE RECEBEMOS:');
      debugPrint('   ${response.body}');
      debugPrint('═══════════════════════════════════════════');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['success'] == true) {
          debugPrint('✅ Perguntas carregadas com sucesso!');
          if (data.containsKey('data')) {
            final quizData = data['data'];
            debugPrint('📊 Quiz: ${quizData['quiz_titulo']}');
            debugPrint('📝 Total de perguntas: ${(quizData['perguntas'] as List).length}');
            if (quizData.containsKey('max_tentativas')) {
              debugPrint('🔄 Máximo de tentativas: ${quizData['max_tentativas']}');
            }
            if (quizData.containsKey('pontuacao_minima')) {
              debugPrint('🎯 Pontuação mínima: ${quizData['pontuacao_minima']}%');
            }
            debugPrint('═══════════════════════════════════════════');
            return quizData;
          }
          return null;
        } else {
          // Log em caso de erro
          debugPrint('❌ API retornou success: false');
          debugPrint('📄 Resposta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        // Log em caso de erro
        debugPrint('❌ ERRO AO BUSCAR PERGUNTAS DO QUIZ');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      // Log em caso de erro
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO BUSCAR PERGUNTAS DO QUIZ');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Quiz ID: $quizId');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Envia as respostas de um quiz
  Future<Map<String, dynamic>?> submitQuizRespostas(int quizId, Map<String, dynamic> respostas) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📤 ENVIANDO RESPOSTAS DO QUIZ');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Quiz ID: $quizId');
      debugPrint('📤 O QUE ESTAMOS ENVIANDO:');
      debugPrint('   ${json.encode(respostas)}');
      debugPrint('═══════════════════════════════════════════');

      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      final endpoint = '${ApiConstants.baseUrl}/api/quiz/$quizId/responder';
      debugPrint('🌐 Endpoint: $endpoint');

      final response = await _client.post(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode(respostas),
      ).timeout(const Duration(seconds: 15));

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📥 RESPOSTA RECEBIDA DA API');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📥 O QUE RECEBEMOS:');
      debugPrint('   ${response.body}');
      debugPrint('═══════════════════════════════════════════');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = json.decode(response.body);
        if (data['success'] == true && data.containsKey('data')) {
          debugPrint('✅ Respostas enviadas com sucesso!');
          debugPrint('📊 Dados do resultado:');
          debugPrint('   ${json.encode(data['data'])}');
          debugPrint('═══════════════════════════════════════════');
          return data['data'];
        } else {
          debugPrint('❌ API retornou success: false ou sem data');
          debugPrint('   Resposta completa: ${json.encode(data)}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        // Log em caso de erro
        debugPrint('❌ ERRO AO ENVIAR RESPOSTAS DO QUIZ');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📤 O QUE ENVIAMOS:');
        debugPrint('   ${json.encode(respostas)}');
        debugPrint('📥 O QUE RECEBEMOS:');
        debugPrint('   ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      // Log em caso de erro
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO ENVIAR RESPOSTAS DO QUIZ');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Quiz ID: $quizId');
      debugPrint('📤 O QUE ENVIAMOS:');
      debugPrint('   ${json.encode(respostas)}');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  static String? _generateBadge(Map<String, dynamic> quiz) {
    final dataExpiracao = quiz['data_expiracao'] as String?;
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
}

