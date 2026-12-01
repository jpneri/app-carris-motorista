import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'api_constants.dart';
import 'auth_service.dart';
import '../services/auth_state_service.dart';

class RecompensaService {
  final http.Client _client;
  final AuthService _authService;

  RecompensaService(this._client, this._authService);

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

  /// Busca todas as categorias de recompensas disponíveis
  Future<Map<String, dynamic>?> getCategorias() async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🔍 BUSCANDO CATEGORIAS DE RECOMPENSAS');
      debugPrint('═══════════════════════════════════════════');

      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para buscar categorias');
        return null;
      }

      final response = await _client.get(
        Uri.parse(ApiConstants.recompensaCategoriasEndpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          debugPrint('✅ Categorias carregadas com sucesso!');
          debugPrint('═══════════════════════════════════════════');
          return data['data'] as Map<String, dynamic>;
        } else {
          debugPrint('❌ API retornou success: false');
          debugPrint('📄 Mensagem: ${data['message'] ?? 'N/A'}');
          return null;
        }
      } else if (response.statusCode == 401) {
        debugPrint('❌ ERRO 401 - Não autorizado');
        await _handleUnauthorized();
        return null;
      } else {
        debugPrint('❌ ERRO AO BUSCAR CATEGORIAS');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        return null;
      }
    } catch (e) {
      debugPrint('❌ ERRO AO BUSCAR CATEGORIAS');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Busca todas as recompensas disponíveis (com filtros opcionais)
  Future<List<Map<String, dynamic>>> getRecompensas({
    int? categoriaId,
    String? filtro,
  }) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🔍 BUSCANDO RECOMPENSAS');
      debugPrint('═══════════════════════════════════════════');
      if (categoriaId != null) {
        debugPrint('📂 Categoria ID: $categoriaId');
      }
      if (filtro != null) {
        debugPrint('🔍 Filtro: $filtro');
      }

      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para buscar recompensas');
        return [];
      }

      // Monta URL com query parameters
      final uri = Uri.parse(ApiConstants.recompensaListEndpoint).replace(
        queryParameters: {
          if (categoriaId != null) 'categoria_id': categoriaId.toString(),
          if (filtro != null) 'filtro': filtro,
        },
      );

      debugPrint('🌐 Endpoint: $uri');

      final response = await _client.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          final produtos = data['data']['produtos'] as List<dynamic>? ?? [];
          debugPrint('✅ ${produtos.length} recompensas carregadas!');
          
          // Debug: verifica campos de cada produto
          for (var p in produtos) {
            final produto = p as Map<String, dynamic>;
            debugPrint('📦 Produto: ${produto['titulo']} | dias_restantes: ${produto['dias_restantes']} | prazo_trocar: ${produto['prazo_trocar']}');
          }
          
          debugPrint('═══════════════════════════════════════════');
          return produtos.map((p) => p as Map<String, dynamic>).toList();
        } else {
          debugPrint('❌ API retornou success: false');
          debugPrint('📄 Mensagem: ${data['message'] ?? 'N/A'}');
          return [];
        }
      } else if (response.statusCode == 401) {
        debugPrint('❌ ERRO 401 - Não autorizado');
        await _handleUnauthorized();
        return [];
      } else {
        debugPrint('❌ ERRO AO BUSCAR RECOMPENSAS');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        return [];
      }
    } catch (e) {
      debugPrint('❌ ERRO AO BUSCAR RECOMPENSAS');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return [];
    }
  }

  /// Busca detalhes completos de uma recompensa específica
  Future<Map<String, dynamic>?> getRecompensaDetalhes(int recompensaId) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🔍 BUSCANDO DETALHES DA RECOMPENSA');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Recompensa ID: $recompensaId');

      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para buscar detalhes');
        return null;
      }

      final endpoint =
          '${ApiConstants.recompensaDetalhesBaseEndpoint}/$recompensaId';
      debugPrint('🌐 Endpoint: $endpoint');

      final response = await _client.get(
        Uri.parse(endpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          debugPrint('✅ Detalhes da recompensa carregados com sucesso!');
          debugPrint('═══════════════════════════════════════════');
          return data['data'] as Map<String, dynamic>;
        } else {
          debugPrint('❌ API retornou success: false');
          debugPrint('📄 Mensagem: ${data['message'] ?? 'N/A'}');
          return null;
        }
      } else if (response.statusCode == 401) {
        debugPrint('❌ ERRO 401 - Não autorizado');
        await _handleUnauthorized();
        return null;
      } else {
        debugPrint('❌ ERRO AO BUSCAR DETALHES DA RECOMPENSA');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        return null;
      }
    } catch (e) {
      debugPrint('❌ ERRO AO BUSCAR DETALHES DA RECOMPENSA');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  /// Cria uma nova troca de recompensa
  /// O sistema valida automaticamente o saldo do usuário antes de criar a troca
  Future<Map<String, dynamic>?> criarTroca({
    required int recompensaId,
    required double valor,
    required String moeda, // "ouro" ou "prata"
  }) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🔄 CRIANDO TROCA DE RECOMPENSA');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Recompensa ID: $recompensaId');
      debugPrint('💰 Valor: $valor');
      debugPrint('🪙 Moeda: $moeda');

      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para criar troca');
        return null;
      }

      // Valida moeda
      final moedaLower = moeda.toLowerCase().trim();
      if (moedaLower != 'ouro' && moedaLower != 'prata') {
        debugPrint('❌ Moeda inválida: $moeda');
        debugPrint('✅ Use "ouro" ou "prata"');
        return null;
      }

      // Prepara body da requisição
      final body = json.encode({
        'recompensa_id': recompensaId,
        'valor': valor,
        'moeda': moedaLower,
      });

      debugPrint('📦 Body: $body');
      debugPrint('🌐 Endpoint: ${ApiConstants.trocaEndpoint}');

      final response = await _client.post(
        Uri.parse(ApiConstants.trocaEndpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: body,
      ).timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📄 Resposta: ${response.body}');

      if (response.statusCode == 201) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          debugPrint('✅ Troca criada com sucesso!');
          debugPrint('📋 Dados: ${data['data']}');
          debugPrint('═══════════════════════════════════════════');
          return data['data'] as Map<String, dynamic>;
        } else {
          debugPrint('❌ API retornou success: false');
          debugPrint('📄 Mensagem: ${data['message'] ?? 'N/A'}');
          return null;
        }
      } else if (response.statusCode == 400) {
        // Erro de validação ou saldo insuficiente
        final data = json.decode(response.body);
        debugPrint('❌ ERRO 400 - ${data['message'] ?? 'Dados inválidos'}');
        debugPrint('═══════════════════════════════════════════');
        return {'error': data['message'] ?? 'Erro ao criar troca'};
      } else if (response.statusCode == 401) {
        debugPrint('❌ ERRO 401 - Não autorizado');
        await _handleUnauthorized();
        return null;
      } else if (response.statusCode == 403) {
        final data = json.decode(response.body);
        debugPrint('❌ ERRO 403 - ${data['message'] ?? 'Acesso negado'}');
        debugPrint('═══════════════════════════════════════════');
        return {'error': data['message'] ?? 'Acesso negado'};
      } else if (response.statusCode == 404) {
        final data = json.decode(response.body);
        debugPrint('❌ ERRO 404 - ${data['message'] ?? 'Não encontrado'}');
        debugPrint('═══════════════════════════════════════════');
        return {'error': data['message'] ?? 'Recompensa não encontrada'};
      } else {
        debugPrint('❌ ERRO AO CRIAR TROCA');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        debugPrint('═══════════════════════════════════════════');
        return {'error': 'Erro ao criar troca'};
      }
    } catch (e) {
      debugPrint('❌ ERRO AO CRIAR TROCA');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return {'error': 'Erro ao criar troca: $e'};
    }
  }

  /// Busca todas as trocas do usuário autenticado
  Future<List<Map<String, dynamic>>> getMinhasTrocas() async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🔍 BUSCANDO MINHAS TROCAS');
      debugPrint('═══════════════════════════════════════════');

      final token = await _authService.getSavedToken();
      if (token == null) {
        debugPrint('❌ Token não encontrado para buscar trocas');
        return [];
      }

      debugPrint('🌐 Endpoint: ${ApiConstants.minhasTrocasEndpoint}');

      final response = await _client.get(
        Uri.parse(ApiConstants.minhasTrocasEndpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      debugPrint('📡 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          final trocas = data['data']['trocas'] as List<dynamic>? ?? [];
          debugPrint('✅ ${trocas.length} trocas carregadas!');
          debugPrint('═══════════════════════════════════════════');
          
          // Mapeia os dados da API para o formato esperado pelo app
          return trocas.map((troca) {
            final trocaMap = troca as Map<String, dynamic>;
            
            // Mapeia status da API para o formato do app
            String statusApp = 'Pendente';
            final statusApi = (trocaMap['status'] as String? ?? '').toLowerCase();
            switch (statusApi) {
              case 'pendente':
                statusApp = 'Pendente';
                break;
              case 'confirmada':
                statusApp = 'Confirmada';
                break;
              case 'disponivel':
                statusApp = 'Disponível';
                break;
              case 'retirada':
                statusApp = 'Retirada';
                break;
            }
            
            // Mapeia tipo da API para categoria de exibição
            String categoriaExibicao = 'Produtos';
            final tipoApi = (trocaMap['tipo'] as String? ?? '').toLowerCase();
            switch (tipoApi) {
              case 'experiencia':
                categoriaExibicao = 'Experiências';
                break;
              case 'produto':
                categoriaExibicao = 'Produtos';
                break;
              case 'servico':
                categoriaExibicao = 'Serviços';
                break;
              default:
                // Se não tiver tipo, tenta usar categoria
                final categoria = trocaMap['categoria'] ?? trocaMap['categoria_nome'] ?? '';
                if (categoria.toLowerCase().contains('experiência') || 
                    categoria.toLowerCase().contains('experiencia')) {
                  categoriaExibicao = 'Experiências';
                } else if (categoria.toLowerCase().contains('serviço') || 
                           categoria.toLowerCase().contains('servico')) {
                  categoriaExibicao = 'Serviços';
                } else {
                  categoriaExibicao = 'Produtos';
                }
            }
            
            return {
              'id': trocaMap['id'],
              'recompensa_id': trocaMap['recompensa_id'],
              'title': trocaMap['titulo'] ?? '',
              'tipo': tipoApi, // Mantém o tipo original da API
              'category': categoriaExibicao, // Categoria formatada para exibição
              'status': statusApp,
              'valor': trocaMap['valor'] ?? 0,
              'moeda': trocaMap['moeda'] ?? 'ouro',
              'data_criacao': trocaMap['data_criacao'] ?? '',
              'exchangeDate': trocaMap['data_criacao_formatada'] ?? '',
              'description': trocaMap['descricao'] ?? 'Breve instrução',
              'instrucoes': trocaMap['instrucoes'] ?? '',
              'image': trocaMap['imagem_url'] ?? '',
              'imagem_url': trocaMap['imagem_url'] ?? '',
            };
          }).toList();
        } else {
          debugPrint('❌ API retornou success: false');
          debugPrint('📄 Mensagem: ${data['message'] ?? 'N/A'}');
          return [];
        }
      } else if (response.statusCode == 401) {
        debugPrint('❌ ERRO 401 - Não autorizado');
        await _handleUnauthorized();
        return [];
      } else if (response.statusCode == 403) {
        final data = json.decode(response.body);
        debugPrint('❌ ERRO 403 - ${data['message'] ?? 'Acesso negado'}');
        debugPrint('═══════════════════════════════════════════');
        return [];
      } else {
        debugPrint('❌ ERRO AO BUSCAR TROCAS');
        debugPrint('📡 Status Code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        return [];
      }
    } catch (e) {
      debugPrint('❌ ERRO AO BUSCAR TROCAS');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      return [];
    }
  }

  /// Converte produto da API para formato usado no app
  static Map<String, dynamic> convertApiProductToAppFormat(
      Map<String, dynamic> apiProduct) {
    final pontos = apiProduct['pontos'] as Map<String, dynamic>;
    final tipoMoeda = pontos['tipo_moeda'] as String;

    // Determinar asset path do ícone da moeda
    // prata → usa diamante.png (moeda prateada)
    // ouro → usa estela.png (moeda dourada)
    String coinAsset;
    final tipoMoedaLower = tipoMoeda.toLowerCase().trim();
    if (tipoMoedaLower == 'prata') {
      coinAsset = 'assets/images/diamante.png';
    } else {
      // Para "ouro" ou qualquer outro valor, usa estela.png
      coinAsset = 'assets/images/estela.png';
    }

    return {
      'id': apiProduct['id'].toString(),
      'title': apiProduct['titulo'] ?? '',
      'type': apiProduct['tipo_prazo'] ?? '',
      'categoria': apiProduct['categoria_nome'] ?? '',
      'points': {
        'value': pontos['valor_atual']?.toString() ?? '0',
        'originalValue': pontos['valor_original']?.toString(),
        'type': tipoMoeda,
        'hasDiscount': pontos['tem_desconto'] ?? false,
      },
      'image': apiProduct['imagem_url'] ?? '',
      'coin': coinAsset,
      // Campos adicionais da API (para uso futuro)
      'api_data': apiProduct,
    };
  }
}
