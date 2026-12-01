import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'api_constants.dart';
import 'auth_service.dart';

class DesafioService {
  final http.Client _client;
  final AuthService _authService;

  DesafioService(this._client, this._authService);

  /// Busca a lista de desafios da API
  Future<List<Map<String, dynamic>>> getDesafioList({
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
      final uri = Uri.parse(ApiConstants.desafioListEndpoint).replace(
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
          return filteredRecords
              .map((record) => record as Map<String, dynamic>)
              .toList();
        } else {
          return [];
        }
      } else {
        // Log apenas em caso de erro
        debugPrint('═══════════════════════════════════════════');
        debugPrint('❌ ERRO AO BUSCAR DESAFIOS');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return [];
      }
    } catch (e) {
      // Log apenas em caso de erro
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO BUSCAR DESAFIOS');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return [];
    }
  }

  /// Converte um desafio da API para o formato usado na interface
  static Map<String, dynamic> convertDesafioToCardFormat(
      Map<String, dynamic> desafio) {
    // Lógica para escolher a moeda com maior valor
    final ouroRaw = desafio['recompensa_moeda_ouro'];
    final prataRaw = desafio['recompensa_moeda_prata'];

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
    final imagemUrlRaw = desafio['imagem_url'] ??
        desafio['imagem']; // Fallback para compatibilidade
    if (imagemUrlRaw != null && imagemUrlRaw.toString().isNotEmpty) {
      final imagemUrlStr = imagemUrlRaw.toString();
      if (imagemUrlStr.startsWith('http')) {
        imageUrl = imagemUrlStr;
      } else {
        imageUrl = '${ApiConstants.baseUrl}/$imagemUrlStr';
      }
    }

    return {
      'id': desafio['id'],
      'icon': imageUrl ?? 'assets/images/menu_interacoes.png',
      'title': desafio['nome'] ?? 'Desafio',
      'subtitle': desafio['subtitulo'] ?? 'Desafio',
      'description':
          desafio['descricao'] as String? ?? '', // Inclui descrição da API
      'instrucoes':
          desafio['instrucoes'] as String? ?? '', // Inclui instruções da API
      'value': valor > 0 ? '+$valor' : '+0',
      'valueIcon':
          usaOuro ? 'assets/images/estela.png' : 'assets/images/diamante.png',
      'badge': _generateBadge(desafio),
      'tipo_quantidade_pessoas':
          desafio['tipo_quantidade_pessoas'] as String? ?? 'Individual',
      'is_grupo': desafio['is_grupo'] as bool? ?? false,
      'data_expiracao': desafio['data_expiracao'] as String?,
    };
  }

  /// Busca as perguntas de um desafio específico
  Future<Map<String, dynamic>?> getDesafioPerguntas(int desafioId) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        return null;
      }

      final endpoint =
          '${ApiConstants.baseUrl}/api/desafio/$desafioId/perguntas';

      final response = await _client.get(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true && data.containsKey('data')) {
          return data['data'];
        } else {
          // Log em caso de erro
          debugPrint('═══════════════════════════════════════════');
          debugPrint('❌ ERRO AO BUSCAR PERGUNTAS DO DESAFIO');
          debugPrint('═══════════════════════════════════════════');
          debugPrint('🆔 Desafio ID: $desafioId');
          debugPrint('❌ API retornou success: false ou sem data');
          debugPrint('📄 Resposta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        // Log em caso de erro
        debugPrint('═══════════════════════════════════════════');
        debugPrint('❌ ERRO AO BUSCAR PERGUNTAS DO DESAFIO');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('🆔 Desafio ID: $desafioId');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      // Log em caso de erro
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO BUSCAR PERGUNTAS DO DESAFIO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Desafio ID: $desafioId');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Envia as respostas de um desafio (com suporte a upload de arquivos)
  /// Se houver arquivos, usa multipart/form-data, caso contrário usa JSON
  Future<Map<String, dynamic>?> submitDesafioRespostas(
    int desafioId,
    Map<String, dynamic> respostas,
    Map<String, File?>? arquivos,
  ) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      final endpoint =
          '${ApiConstants.baseUrl}/api/desafio/$desafioId/responder';

      // Verifica se há arquivos para enviar
      if (arquivos != null && arquivos.values.any((file) => file != null)) {
        // Usa multipart/form-data quando há arquivos
        return await _submitWithMultipart(
            desafioId, endpoint, token, respostas, arquivos);
      } else {
        // Usa JSON quando não há arquivos
        return await _submitWithJson(desafioId, endpoint, token, respostas);
      }
    } catch (e) {
      // Log em caso de erro
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO ENVIAR RESPOSTAS DO DESAFIO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Desafio ID: $desafioId');
      debugPrint('📤 O QUE ENVIAMOS:');
      debugPrint('   Respostas: ${json.encode(respostas)}');
      debugPrint('   Arquivos: ${arquivos?.length ?? 0} arquivo(s)');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Envia usando JSON (sem arquivos)
  Future<Map<String, dynamic>?> _submitWithJson(
    int desafioId,
    String endpoint,
    String token,
    Map<String, dynamic> respostas,
  ) async {
    final payload = <String, dynamic>{
      'respostas': respostas,
    };

    final response = await _client
        .post(
          Uri.parse(endpoint),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: json.encode(payload),
        )
        .timeout(const Duration(seconds: 15));

    return _handleResponse(desafioId, response, payload, null);
  }

  /// Envia usando multipart/form-data (com arquivos)
  Future<Map<String, dynamic>?> _submitWithMultipart(
    int desafioId,
    String endpoint,
    String token,
    Map<String, dynamic> respostas,
    Map<String, File?> arquivos,
  ) async {
    debugPrint('');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('📤 PREPARANDO ENVIO MULTIPART/FORM-DATA');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('🌐 Endpoint: $endpoint');
    debugPrint('📋 Método: POST (multipart/form-data)');
    debugPrint('');

    var request = http.MultipartRequest('POST', Uri.parse(endpoint));

    // Adiciona o token no header
    request.headers['Authorization'] = 'Bearer $token';

    // Adiciona as respostas como string JSON
    final respostasJson = json.encode(respostas);
    request.fields['respostas'] = respostasJson;
    debugPrint('📝 Campo "respostas":');
    debugPrint('   $respostasJson');
    debugPrint('');

    // Adiciona os arquivos no formato arquivos[{pergunta_id}]
    int arquivosAdicionados = 0;
    for (var entry in arquivos.entries) {
      final perguntaId = entry.key;
      final file = entry.value;

      if (file != null && await file.exists()) {
        final fileStream = http.ByteStream(file.openRead());
        final fileLength = await file.length();
        final fileName = file.path.split('/').last;

        // Determina o content type baseado na extensão
        MediaType? contentType;
        final extension = fileName.split('.').last.toLowerCase();

        if (['jpg', 'jpeg'].contains(extension)) {
          contentType = MediaType('image', 'jpeg');
        } else if (extension == 'png') {
          contentType = MediaType('image', 'png');
        } else if (extension == 'gif') {
          contentType = MediaType('image', 'gif');
        } else if (extension == 'pdf') {
          contentType = MediaType('application', 'pdf');
        } else if (['doc', 'docx'].contains(extension)) {
          contentType = MediaType('application', 'msword');
        } else if (['xls', 'xlsx'].contains(extension)) {
          contentType = MediaType('application', 'vnd.ms-excel');
        } else if (extension == 'zip') {
          contentType = MediaType('application', 'zip');
        } else {
          contentType = MediaType('application', 'octet-stream');
        }

        final multipartFile = http.MultipartFile(
          'arquivos[$perguntaId]', // Formato: arquivos[1], arquivos[2], etc.
          fileStream,
          fileLength,
          filename: fileName,
          contentType: contentType,
        );

        request.files.add(multipartFile);
        arquivosAdicionados++;

        debugPrint('📎 Arquivo adicionado:');
        debugPrint('   Campo: arquivos[$perguntaId]');
        debugPrint('   Nome: $fileName');
        debugPrint('   Tamanho: ${(fileLength / 1024).toStringAsFixed(2)} KB');
        debugPrint('   Content-Type: ${contentType.toString()}');
        debugPrint('');
      } else {
        debugPrint('⚠️ Arquivo não encontrado para pergunta $perguntaId');
      }
    }

    debugPrint('📊 Resumo do multipart:');
    debugPrint('   Campos: 1 (respostas)');
    debugPrint('   Arquivos: $arquivosAdicionados');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('⏰ Enviando requisição...');

    // Envia a requisição
    final streamedResponse =
        await request.send().timeout(const Duration(seconds: 30));
    final response = await http.Response.fromStream(streamedResponse);

    debugPrint('✅ Requisição enviada!');
    debugPrint('📡 Status Code recebido: ${response.statusCode}');
    debugPrint('');

    return _handleResponse(desafioId, response, respostas, arquivos);
  }

  /// Processa a resposta da API
  Future<Map<String, dynamic>?> _handleResponse(
    int desafioId,
    http.Response response,
    Map<String, dynamic> respostas,
    Map<String, File?>? arquivos,
  ) async {
    if (response.statusCode == 200 || response.statusCode == 201) {
      try {
        final data = json.decode(response.body);
        if (data['success'] == true && data.containsKey('data')) {
          return data['data'];
        } else {
          // Log em caso de erro
          debugPrint('═══════════════════════════════════════════');
          debugPrint('❌ ERRO AO ENVIAR RESPOSTAS DO DESAFIO');
          debugPrint('═══════════════════════════════════════════');
          debugPrint('🆔 Desafio ID: $desafioId');
          debugPrint('📡 Status Code: ${response.statusCode}');
          debugPrint('❌ API retornou success: false ou sem data');
          debugPrint('');
          debugPrint('📤 O QUE ENVIAMOS:');
          debugPrint('   Respostas: ${json.encode(respostas)}');
          if (arquivos != null) {
            debugPrint('   Total de arquivos: ${arquivos.length}');
            arquivos.forEach((perguntaId, arquivo) {
              if (arquivo != null) {
                debugPrint(
                    '      - Pergunta $perguntaId: ${arquivo.path.split("/").last}');
              }
            });
          }
          debugPrint('');
          debugPrint('📥 O QUE RECEBEMOS:');
          try {
            final errorData = json.decode(response.body);
            debugPrint('   Success: ${errorData['success']}');
            if (errorData.containsKey('message')) {
              debugPrint('   Mensagem: ${errorData['message']}');
            }
            if (errorData.containsKey('errors')) {
              debugPrint('   Erros: ${json.encode(errorData['errors'])}');
            }
            debugPrint('   Resposta completa: ${json.encode(errorData)}');
          } catch (e) {
            debugPrint('   Resposta bruta: ${response.body}');
          }
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } catch (e) {
        // Log em caso de erro ao decodificar
        debugPrint('═══════════════════════════════════════════');
        debugPrint('❌ ERRO AO DECODIFICAR RESPOSTA');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('🆔 Desafio ID: $desafioId');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📥 Resposta bruta: ${response.body}');
        debugPrint('❌ Erro ao decodificar: $e');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } else {
      // Log em caso de erro
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO ENVIAR RESPOSTAS DO DESAFIO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Desafio ID: $desafioId');
      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📋 Status Message: ${response.reasonPhrase}');
      debugPrint('');
      debugPrint('📤 O QUE ENVIAMOS:');
      debugPrint('   Respostas (${respostas.length}):');
      respostas.forEach((perguntaId, resposta) {
        if (resposta is List) {
          debugPrint('      - Pergunta $perguntaId: [${resposta.join(", ")}]');
        } else {
          debugPrint('      - Pergunta $perguntaId: "$resposta"');
        }
      });
      if (arquivos != null && arquivos.isNotEmpty) {
        debugPrint('   Arquivos (${arquivos.length}):');
        arquivos.forEach((perguntaId, arquivo) {
          if (arquivo != null) {
            debugPrint(
                '      - Pergunta $perguntaId: ${arquivo.path.split("/").last}');
          }
        });
      } else {
        debugPrint('   Arquivos: Nenhum');
      }
      debugPrint('');
      debugPrint('📥 O QUE RECEBEMOS:');
      try {
        final errorData = json.decode(response.body);
        debugPrint('   Success: ${errorData['success']}');
        if (errorData.containsKey('message')) {
          debugPrint('   ⚠️ Mensagem de erro: ${errorData['message']}');
        }
        if (errorData.containsKey('errors')) {
          debugPrint('   Erros detalhados:');
          final errors = errorData['errors'];
          if (errors is Map) {
            errors.forEach((key, value) {
              debugPrint('      - $key: $value');
            });
          } else {
            debugPrint('      ${json.encode(errors)}');
          }
        }
        debugPrint('   Resposta completa: ${json.encode(errorData)}');
      } catch (e) {
        debugPrint('   Resposta bruta: ${response.body}');
      }
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Busca os grupos/convites de um desafio específico
  Future<Map<String, dynamic>?> buscarGruposDesafio(int desafioId) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      final endpoint =
          '${ApiConstants.desafioGrupoDesafioBaseEndpoint}/$desafioId';

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📥 BUSCANDO GRUPOS DO DESAFIO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🌐 Endpoint: $endpoint');
      debugPrint('🆔 Desafio ID: $desafioId');
      debugPrint('⏰ Enviando requisição...');

      final response = await _client.get(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📥 Resposta: ${response.body}');

      if (response.statusCode == 200) {
        try {
          final data = json.decode(response.body);
          if (data['success'] == true && data.containsKey('data')) {
            // Se retornar false, significa que não há grupos
            if (data['data'] == false) {
              debugPrint('ℹ️ Nenhum grupo encontrado para este desafio');
              debugPrint('═══════════════════════════════════════════');
              return null;
            }

            // Se retornar dados, retorna o objeto completo
            debugPrint('✅ Grupos encontrados: ${data['data']}');
            debugPrint('═══════════════════════════════════════════');
            return data['data'];
          } else {
            debugPrint('❌ API retornou success: false ou sem data');
            debugPrint('📄 Resposta: ${response.body}');
            debugPrint('═══════════════════════════════════════════');
            return null;
          }
        } catch (e) {
          debugPrint('❌ Erro ao decodificar resposta: $e');
          debugPrint('📄 Resposta bruta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        debugPrint('❌ Erro ao buscar grupos');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO BUSCAR GRUPOS DO DESAFIO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Desafio ID: $desafioId');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Envia convites para um desafio em grupo
  Future<Map<String, dynamic>?> enviarConviteDesafioGrupo(
    int desafioId,
    List<int> convidados,
  ) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      final endpoint = ApiConstants.desafioGrupoConviteEndpoint;

      final payload = <String, dynamic>{
        'desafio_id': desafioId,
        'convidados': convidados,
      };

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📤 ENVIANDO CONVITES PARA DESAFIO EM GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🌐 Endpoint: $endpoint');
      debugPrint('🆔 Desafio ID: $desafioId');
      debugPrint('👥 Convidados: $convidados');
      debugPrint('📋 Payload: ${json.encode(payload)}');
      debugPrint('⏰ Enviando requisição...');

      final response = await _client
          .post(
            Uri.parse(endpoint),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: json.encode(payload),
          )
          .timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📥 Resposta: ${response.body}');

      if (response.statusCode == 201) {
        try {
          final data = json.decode(response.body);
          if (data['success'] == true && data.containsKey('data')) {
            debugPrint('✅ Convites enviados com sucesso!');
            debugPrint('📊 Dados: ${json.encode(data['data'])}');
            debugPrint('═══════════════════════════════════════════');
            return data['data'];
          } else {
            debugPrint('❌ API retornou success: false ou sem data');
            debugPrint('📄 Resposta: ${response.body}');
            debugPrint('═══════════════════════════════════════════');
            return null;
          }
        } catch (e) {
          debugPrint('❌ Erro ao decodificar resposta: $e');
          debugPrint('📄 Resposta bruta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        debugPrint('❌ Erro ao enviar convites');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO ENVIAR CONVITES');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Desafio ID: $desafioId');
      debugPrint('👥 Convidados: $convidados');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Convidado aceita o convite recebido (apenas o próprio usuário)
  Future<Map<String, dynamic>?> aceitarConviteGrupo(int conviteId) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      final endpoint =
          '${ApiConstants.desafioGrupoConviteBaseEndpoint}/$conviteId/aceitar';

      final response = await _client.post(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final data = json.decode(response.body);
          if (data['success'] == true) {
            return data['data'] ?? data;
          }
        } catch (_) {}
      }
      return null;
    } catch (e) {
      debugPrint('❌ Erro ao aceitar convite: $e');
      return null;
    }
  }

  /// Solicita entrada em um grupo de desafio
  Future<Map<String, dynamic>?> solicitarEntradaGrupo(int conviteId) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      // Endpoint correto: /api/desafio/grupo/convite/{id}/solicitar
      final endpoint = '${ApiConstants.desafioGrupoConviteBaseEndpoint}/$conviteId/solicitar';

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📤 SOLICITANDO ENTRADA NO GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🌐 Endpoint: $endpoint');
      debugPrint('🆔 Convite ID: $conviteId');
      debugPrint('⏰ Enviando requisição...');

      final response = await _client.post(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📥 Resposta: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final data = json.decode(response.body);
          if (data['success'] == true) {
            debugPrint('✅ Solicitação enviada com sucesso!');
            debugPrint('═══════════════════════════════════════════');
            return data['data'] ?? data;
          } else {
            debugPrint('❌ API retornou success: false');
            debugPrint('📄 Resposta: ${response.body}');
            debugPrint('═══════════════════════════════════════════');
            return null;
          }
        } catch (e) {
          debugPrint('❌ Erro ao decodificar resposta: $e');
          debugPrint('📄 Resposta bruta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        debugPrint('❌ Erro ao solicitar entrada');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO SOLICITAR ENTRADA NO GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Convite ID: $conviteId');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Busca todos os grupos do usuário autenticado
  Future<Map<String, dynamic>?> buscarMeusGrupos() async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      final endpoint = ApiConstants.desafioGrupoMeusGruposEndpoint;

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📥 BUSCANDO MEUS GRUPOS');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🌐 Endpoint: $endpoint');
      debugPrint('⏰ Enviando requisição...');

      final response = await _client.get(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📥 Resposta: ${response.body}');

      if (response.statusCode == 200) {
        try {
          final data = json.decode(response.body);
          if (data['success'] == true && data.containsKey('data')) {
            debugPrint('✅ Grupos encontrados: ${data['data']}');
            debugPrint('═══════════════════════════════════════════');
            return data['data'];
          } else {
            debugPrint('❌ API retornou success: false ou sem data');
            debugPrint('📄 Resposta: ${response.body}');
            debugPrint('═══════════════════════════════════════════');
            return null;
          }
        } catch (e) {
          debugPrint('❌ Erro ao decodificar resposta: $e');
          debugPrint('📄 Resposta bruta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        debugPrint('❌ Erro ao buscar meus grupos');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      debugPrint('❌ Erro ao buscar meus grupos: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Remove o usuário autenticado de um grupo
  /// Funciona para líder, membro ou usuário com solicitação pendente
  Future<Map<String, dynamic>?> sairDoGrupo(int conviteId) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      // Endpoint: /api/desafio/grupo/convite/{id}/sair
      final endpoint = '${ApiConstants.desafioGrupoConviteBaseEndpoint}/$conviteId/sair';

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚪 SAINDO DO GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🌐 Endpoint: $endpoint');
      debugPrint('🆔 Convite ID: $conviteId');
      debugPrint('⏰ Enviando requisição...');

      final response = await _client.post(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📥 Resposta: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final data = json.decode(response.body);
          if (data['success'] == true) {
            debugPrint('✅ Saída do grupo realizada com sucesso!');
            debugPrint('📄 Mensagem: ${data['message'] ?? 'Você saiu do grupo'}');
            debugPrint('═══════════════════════════════════════════');
            return data['data'] ?? data;
          } else {
            debugPrint('❌ API retornou success: false');
            debugPrint('📄 Resposta: ${response.body}');
            debugPrint('═══════════════════════════════════════════');
            return null;
          }
        } catch (e) {
          debugPrint('❌ Erro ao decodificar resposta: $e');
          debugPrint('📄 Resposta bruta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        debugPrint('❌ Erro ao sair do grupo');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO SAIR DO GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Convite ID: $conviteId');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Busca detalhes completos de um grupo específico, incluindo membros
  /// Ideal para exibir a página "Sugestões de Integração"
  Future<Map<String, dynamic>?> buscarMembrosGrupo(int conviteId) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      // Endpoint: /api/desafio/grupo/convite/{convite_id}/membros
      final endpoint = '${ApiConstants.desafioGrupoMembrosBaseEndpoint}/$conviteId/membros';

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📥 BUSCANDO MEMBROS DO GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🌐 Endpoint: $endpoint');
      debugPrint('🆔 Convite ID: $conviteId');
      debugPrint('⏰ Enviando requisição...');

      final response = await _client.get(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📥 Resposta: ${response.body}');

      if (response.statusCode == 200) {
        try {
          final data = json.decode(response.body);
          if (data['success'] == true && data.containsKey('data')) {
            debugPrint('✅ Membros do grupo encontrados');
            debugPrint('📊 Dados: ${json.encode(data['data'])}');
            debugPrint('═══════════════════════════════════════════');
            return data['data'];
          } else {
            debugPrint('❌ API retornou success: false ou sem data');
            debugPrint('📄 Resposta: ${response.body}');
            debugPrint('═══════════════════════════════════════════');
            return null;
          }
        } catch (e) {
          debugPrint('❌ Erro ao decodificar resposta: $e');
          debugPrint('📄 Resposta bruta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        debugPrint('❌ Erro ao buscar membros do grupo');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO BUSCAR MEMBROS DO GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Convite ID: $conviteId');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Líder aceita um membro pendente ou que solicitou entrada
  Future<Map<String, dynamic>?> aceitarMembroGrupo(
    int conviteId,
    int membroId,
  ) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      // Endpoint: /api/desafio/grupo/convite/{convite_id}/aceitar-membro/{membro_id}
      final endpoint = '${ApiConstants.desafioGrupoConviteBaseEndpoint}/$conviteId/aceitar-membro/$membroId';

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('✅ ACEITANDO MEMBRO NO GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🌐 Endpoint: $endpoint');
      debugPrint('🆔 Convite ID: $conviteId');
      debugPrint('👤 Membro ID: $membroId');
      debugPrint('⏰ Enviando requisição...');

      final response = await _client.post(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📥 Resposta: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final data = json.decode(response.body);
          if (data['success'] == true) {
            debugPrint('✅ Membro aceito com sucesso!');
            debugPrint('📄 Mensagem: ${data['message'] ?? 'Membro aceito'}');
            debugPrint('═══════════════════════════════════════════');
            return data['data'] ?? data;
          } else {
            debugPrint('❌ API retornou success: false');
            debugPrint('📄 Mensagem: ${data['message'] ?? 'Erro desconhecido'}');
            debugPrint('📄 Resposta: ${response.body}');
            debugPrint('═══════════════════════════════════════════');
            return null;
          }
        } catch (e) {
          debugPrint('❌ Erro ao decodificar resposta: $e');
          debugPrint('📄 Resposta bruta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        debugPrint('❌ Erro ao aceitar membro');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO ACEITAR MEMBRO DO GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Convite ID: $conviteId');
      debugPrint('👤 Membro ID: $membroId');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Remove um membro do grupo (apenas líder pode fazer isso)
  Future<Map<String, dynamic>?> removerMembroGrupo(
    int conviteId,
    int membroId,
  ) async {
    try {
      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado');
        return null;
      }

      // Endpoint: /api/desafio/grupo/convite/{convite_id}/remover-membro/{membro_id}
      // Assumindo que existe um endpoint similar para remover
      final endpoint = '${ApiConstants.desafioGrupoConviteBaseEndpoint}/$conviteId/remover-membro/$membroId';

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🗑️ REMOVENDO MEMBRO DO GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🌐 Endpoint: $endpoint');
      debugPrint('🆔 Convite ID: $conviteId');
      debugPrint('👤 Membro ID: $membroId');
      debugPrint('⏰ Enviando requisição...');

      final response = await _client.post(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📥 Resposta: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final data = json.decode(response.body);
          if (data['success'] == true) {
            debugPrint('✅ Membro removido com sucesso!');
            debugPrint('📄 Mensagem: ${data['message'] ?? 'Membro removido'}');
            debugPrint('═══════════════════════════════════════════');
            return data['data'] ?? data;
          } else {
            debugPrint('❌ API retornou success: false');
            debugPrint('📄 Mensagem: ${data['message'] ?? 'Erro desconhecido'}');
            debugPrint('📄 Resposta: ${response.body}');
            debugPrint('═══════════════════════════════════════════');
            return null;
          }
        } catch (e) {
          debugPrint('❌ Erro ao decodificar resposta: $e');
          debugPrint('📄 Resposta bruta: ${response.body}');
          debugPrint('═══════════════════════════════════════════');
          return null;
        }
      } else {
        debugPrint('❌ Erro ao remover membro');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO REMOVER MEMBRO DO GRUPO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Convite ID: $conviteId');
      debugPrint('👤 Membro ID: $membroId');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Gera badge baseado na data de expiração
  static String? _generateBadge(Map<String, dynamic> desafio) {
    final dataExpiracao = desafio['data_expiracao'] as String?;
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
