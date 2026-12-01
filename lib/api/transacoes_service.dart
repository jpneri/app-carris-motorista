import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'api_constants.dart';
import 'auth_service.dart';
import '../services/auth_state_service.dart';

class TransacoesService {
  final http.Client _client;
  final AuthService _authService;

  TransacoesService(this._client, this._authService);

  /// Método privado para lidar com erro 401 (não autorizado)
  Future<void> _handleUnauthorized() async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚨 TRATANDO ERRO 401 - TOKEN INVÁLIDO/EXPIRADO');
      debugPrint('═══════════════════════════════════════════');
      
      // Usa o AuthService para fazer logout
      await _authService.logout();
      
      debugPrint('🔔 Notificando que logout é necessário...');
      
      // Notifica que logout é necessário (isso vai redirecionar para login)
      AuthStateService.requireLogout();
      
      debugPrint('✅ Logout automático concluído');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('');
    } catch (e) {
      debugPrint('❌ Erro ao fazer logout automático: $e');
    }
  }

  /// Busca as transações de moedas do usuário
  /// [pagina] - Número da página (padrão: 1)
  /// [porPagina] - Itens por página (padrão: 20)
  /// [tipo] - Filtro por tipo: 'ganho', 'gasto' ou null para todos
  Future<Map<String, dynamic>?> getTransacoes({
    int pagina = 1,
    int porPagina = 20,
    String? tipo,
  }) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('💰 BUSCANDO TRANSAÇÕES DE MOEDAS');
      debugPrint('═══════════════════════════════════════════');

      // Obter token
      final accessToken = await _authService.getSavedToken();
      if (accessToken == null || accessToken.isEmpty) {
        debugPrint('❌ Token não encontrado. Usuário não está logado.');
        return null;
      }

      debugPrint('✅ Token encontrado: ${accessToken.substring(0, 20)}...');

      // Construir URL com parâmetros
      final baseUri = Uri.parse(ApiConstants.transacoesEndpoint);
      final queryParams = <String, String>{
        'pagina': pagina.toString(),
        'por_pagina': porPagina.toString(),
      };
      
      if (tipo != null && tipo.isNotEmpty) {
        queryParams['tipo'] = tipo;
      }

      final uri = baseUri.replace(queryParameters: queryParams);

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

      debugPrint('🌐 Endpoint base: ${ApiConstants.transacoesEndpoint}');
      debugPrint('🌐 URL completa: ${uri.toString()}');
      debugPrint('📋 Método: GET');
      debugPrint('📋 Parâmetros:');
      queryParams.forEach((key, value) {
        debugPrint('   - $key: $value');
      });
      debugPrint('🔐 Headers:');
      debugPrint('   - Authorization: Bearer ${accessToken.substring(0, 20)}...');
      debugPrint('   - Accept: application/json');
      debugPrint('⏰ Enviando requisição...');

      final startTime = DateTime.now();
      final response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      debugPrint('⏱️  Tempo de resposta: ${duration.inMilliseconds}ms');
      debugPrint('📊 Status Code: ${response.statusCode}');
      debugPrint('📄 Response Body (primeiros 500 caracteres):');
      final bodyPreview = response.body.length > 500 
          ? '${response.body.substring(0, 500)}...' 
          : response.body;
      debugPrint(bodyPreview);

      if (response.statusCode == 200) {
        try {
          final responseData = json.decode(response.body) as Map<String, dynamic>;
          
          if (responseData['success'] == true) {
            debugPrint('✅ Transações obtidas com sucesso!');
            final data = responseData['data'] as Map<String, dynamic>;
            final transacoes = data['transacoes'] as List;
            debugPrint('📊 Total de transações: ${transacoes.length}');
            debugPrint('💰 Saldo atual:');
            if (data['saldo_atual'] != null) {
              final saldo = data['saldo_atual'] as Map<String, dynamic>;
              debugPrint('   - Diamante: ${saldo['diamante'] ?? 0}');
              debugPrint('   - Ouro: ${saldo['ouro'] ?? 0}');
              debugPrint('   - Pontuação Total: ${saldo['pontuacao_total'] ?? 0}');
            }
            return responseData;
          } else {
            debugPrint('⚠️  Resposta não indica sucesso');
            debugPrint('📄 Resposta: ${response.body}');
            return null;
          }
        } catch (parseError) {
          debugPrint('⚠️  Erro ao decodificar JSON: $parseError');
          debugPrint('📄 Resposta bruta: ${response.body}');
          return null;
        }
      } else if (response.statusCode == 401) {
        debugPrint('❌ ERRO 401 - Token inválido ou expirado');
        debugPrint('📄 Resposta: ${response.body}');
        
        // Verifica se a mensagem indica token inválido/expirado
        try {
          final responseData = json.decode(response.body) as Map<String, dynamic>;
          final message = responseData['message'] as String? ?? '';
          if (message.contains('Token inválido') || 
              message.contains('Token expirado') ||
              message.contains('expirado') ||
              message.contains('inválido') ||
              responseData['error'] == 'UNAUTHORIZED') {
            debugPrint('🚨 Token inválido/expirado detectado! Fazendo logout automático...');
            await _handleUnauthorized();
          }
        } catch (e) {
          // Se não conseguir decodificar, assume que é 401 e faz logout
          debugPrint('🚨 Erro 401 detectado! Fazendo logout automático...');
          await _handleUnauthorized();
        }
        debugPrint('═══════════════════════════════════════════');
        return null;
      } else {
        debugPrint('❌ ERRO! Status code: ${response.statusCode}');
        debugPrint('📄 Resposta completa:');
        debugPrint(response.body);
        debugPrint('═══════════════════════════════════════════');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('❌ ERRO AO BUSCAR TRANSAÇÕES');
      debugPrint('❌ Tipo: ${e.runtimeType}');
      debugPrint('❌ Mensagem: $e');
      debugPrint('🔍 Stack Trace: $stackTrace');
      return null;
    }
  }
}

