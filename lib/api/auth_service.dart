import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'api_constants.dart';
import '../services/preferences_service.dart';
import '../services/device_service.dart';
import '../services/auth_state_service.dart';

class AuthService {
  final http.Client _client;
  final PreferencesService _preferencesService;

  AuthService(this._client, [PreferencesService? preferencesService])
      : _preferencesService = preferencesService ?? PreferencesService();


  Future<bool> login(String email, String senha) async {
    try {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🔐 INICIANDO PROCESSO DE LOGIN COMPLETO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📧 Email: $email');
      debugPrint('🔑 Senha: [OCULTA]');

      // Primeiro: Fazer login
      debugPrint('1️⃣ Fazendo login...');
      final loginResponse = await _performLogin(email, senha);

      if (loginResponse == null || !loginResponse['success']) {
        debugPrint('❌ Login falhou');
        return false;
      }

      final accessToken = loginResponse['data']['access_token'];
      final usuario = loginResponse['data']['usuario'];

      debugPrint('✅ Login realizado com sucesso!');
      debugPrint('🔑 Access Token: $accessToken');

      // Segundo: Validar token
      debugPrint('2️⃣ Validando token...');
      final validateResponse = await _validateToken(accessToken);

      if (validateResponse == null || !validateResponse['success']) {
        debugPrint('❌ Validação do token falhou');
        return false;
      }

      debugPrint('✅ Token validado com sucesso!');

      // Terceiro: Atualizar informações do dispositivo
      debugPrint('3️⃣ Atualizando informações do dispositivo...');
      await _updateDevice(accessToken);

      // Quarto: Buscar dados completos do usuário
      debugPrint('4️⃣ Buscando dados do usuário...');
      Map<String, dynamic>? userDataComplete;
      final userDataResponse = await _getUserData(accessToken);

      if (userDataResponse == null || !userDataResponse['success']) {
        debugPrint('⚠️ Não foi possível buscar dados completos do usuário');
        debugPrint('💡 Usando dados básicos do login');
        // Usa os dados básicos do login se não conseguir buscar os completos
        userDataComplete = usuario;
      } else {
        debugPrint('✅ Dados do usuário obtidos!');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('📋 DADOS DO USUÁRIO:');
        debugPrint('═══════════════════════════════════════════');
        userDataComplete = userDataResponse['data'] as Map<String, dynamic>;
        userDataComplete.forEach((key, value) {
          debugPrint('   🔑 $key: $value');
        });
        debugPrint('═══════════════════════════════════════════');
      }

      // Salvar/atualizar todos os dados da sessão e do usuário
      await _preferencesService.setLoggedIn(true);
      
      // Prepara os dados completos para salvar
      final dataToSave = {
        'access_token': accessToken, // Formato principal
        'token_type': loginResponse['data']['token_type'],
        'expires_in': loginResponse['data']['expires_in'],
        'usuario': userDataComplete, // Dados completos do usuário
        'email': email,
        'login_timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      
      await _preferencesService.setUserData(json.encode(dataToSave));

      debugPrint('💾 Dados de sessão e do usuário salvos/atualizados com sucesso!');
      debugPrint('📊 Total de campos salvos: ${dataToSave.length}');
      debugPrint('📋 Campos do usuário: ${userDataComplete?.length ?? 0}');
      debugPrint('🔑 Token salvo como: access_token');
      debugPrint('═══════════════════════════════════════════');

      return true;
    } catch (e) {
      debugPrint('❌ Erro ao fazer login: $e');
      return false;
    }
  }

  // Método privado para fazer login
  Future<Map<String, dynamic>?> _performLogin(
      String email, String senha) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🔐 FAZENDO LOGIN');
      debugPrint('═══════════════════════════════════════════');

      final url = ApiConstants.loginEndpoint;
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      final payload = {
        'email': email,
        'senha': senha,
      };
      final data = json.encode(payload);

      debugPrint('🌐 Endpoint: $url');
      debugPrint('📋 Método: POST');
      debugPrint('🔐 Headers: $headers');
      debugPrint('📦 Payload: {email: $email, senha: [OCULTA]}');
      debugPrint('📄 JSON Body: $data');
      debugPrint('⏰ Enviando requisição...');

      final startTime = DateTime.now();
      final response = await _client
          .post(
            Uri.parse(url),
            headers: headers,
            body: data,
          )
          .timeout(const Duration(seconds: 30));
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📨 RESPOSTA DO LOGIN');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('⏱️  Tempo de resposta: ${duration.inMilliseconds}ms');
      debugPrint('📊 Status Code: ${response.statusCode}');
      debugPrint('📋 Status Message: ${response.reasonPhrase}');
      debugPrint('📏 Tamanho da resposta: ${response.body.length} bytes');
      debugPrint('🔐 Headers da resposta:');
      response.headers.forEach((key, value) {
        debugPrint('   📌 $key: $value');
      });
      debugPrint('');
      debugPrint('📄 CORPO DA RESPOSTA:');
      debugPrint('═══════════════════════════════════════════');
      debugPrint(response.body);
      debugPrint('═══════════════════════════════════════════');

      if (response.statusCode == 200) {
        try {
          final loginData = json.decode(response.body) as Map<String, dynamic>;
          debugPrint('✅ Login realizado com sucesso');
          debugPrint('📋 Estrutura da resposta:');
          loginData.forEach((key, value) {
            debugPrint('   🔑 $key: ${value.runtimeType}');
          });
          return loginData;
        } catch (parseError) {
          debugPrint('⚠️  Erro ao decodificar JSON: $parseError');
          debugPrint('📄 Resposta bruta: ${response.body}');
          return null;
        }
      } else {
        debugPrint('❌ ERRO! Status code: ${response.statusCode}');
        debugPrint('📄 Resposta completa: ${response.body}');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO NA REQUISIÇÃO DE LOGIN');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ Tipo: ${e.runtimeType}');
      debugPrint('❌ Mensagem: $e');
      debugPrint('');
      debugPrint('🔍 STACK TRACE:');
      debugPrint('═══════════════════════════════════════════');
      debugPrint(stackTrace.toString());
      debugPrint('═══════════════════════════════════════════');
      return null;
    }
  }

  // Método privado para validar token
  Future<Map<String, dynamic>?> _validateToken(String accessToken) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🔍 VALIDANDO TOKEN');
      debugPrint('═══════════════════════════════════════════');

      final url = ApiConstants.validateEndpoint;
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

      debugPrint('🌐 Endpoint: $url');
      debugPrint('📋 Método: GET');
      debugPrint('⏰ Enviando requisição...');

      final startTime = DateTime.now();
      final response = await _client
          .get(
            Uri.parse(url),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      debugPrint('⏱️  Tempo de resposta: ${duration.inMilliseconds}ms');
      debugPrint('📊 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        try {
          final validateData =
              json.decode(response.body) as Map<String, dynamic>;
          debugPrint('✅ Token validado com sucesso');
          return validateData;
        } catch (parseError) {
          debugPrint('⚠️  Erro ao decodificar JSON: $parseError');
          debugPrint('📄 Resposta bruta: ${response.body}');
          return null;
        }
      } else if (response.statusCode == 401) {
        debugPrint('❌ ERRO 401 - Token inválido ou expirado');
        debugPrint('📄 Resposta: ${response.body}');
        await _handleUnauthorized();
        return null;
      } else {
        debugPrint('❌ ERRO! Status code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('❌ ERRO NA VALIDAÇÃO DO TOKEN');
      debugPrint('❌ Tipo: ${e.runtimeType}');
      debugPrint('❌ Mensagem: $e');
      debugPrint('🔍 Stack Trace: $stackTrace');
      return null;
    }
  }

  // Método privado para buscar dados do usuário
  Future<Map<String, dynamic>?> _getUserData(String accessToken) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('👤 BUSCANDO DADOS DO USUÁRIO');
      debugPrint('═══════════════════════════════════════════');

      final url = ApiConstants.meEndpoint;
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

      debugPrint('🌐 Endpoint: $url');
      debugPrint('📋 Método: GET');
      debugPrint('⏰ Enviando requisição...');

      final startTime = DateTime.now();
      final response = await _client
          .get(
            Uri.parse(url),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      debugPrint('⏱️  Tempo de resposta: ${duration.inMilliseconds}ms');
      debugPrint('📊 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        try {
          final userData = json.decode(response.body) as Map<String, dynamic>;
          debugPrint('✅ Dados do usuário obtidos com sucesso');
          return userData;
        } catch (parseError) {
          debugPrint('⚠️  Erro ao decodificar JSON: $parseError');
          debugPrint('📄 Resposta bruta: ${response.body}');
          return null;
        }
      } else if (response.statusCode == 401) {
        debugPrint('❌ ERRO 401 - Token inválido ou expirado');
        debugPrint('📄 Resposta: ${response.body}');
        await _handleUnauthorized();
        return null;
      } else {
        debugPrint('❌ ERRO! Status code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('❌ ERRO AO BUSCAR DADOS DO USUÁRIO');
      debugPrint('❌ Tipo: ${e.runtimeType}');
      debugPrint('❌ Mensagem: $e');
      debugPrint('🔍 Stack Trace: $stackTrace');
      return null;
    }
  }

  /// Método público para atualizar informações do dispositivo
  /// Pode ser chamado quando o app é aberto e o usuário já está logado
  Future<void> updateDevice() async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📱 TENTANDO ATUALIZAR DISPOSITIVO');
      debugPrint('═══════════════════════════════════════════');
      
      // Garante que o PreferencesService está inicializado
      await _preferencesService.init();
      
      // Aguarda um pouco para garantir que tudo esteja pronto
      await Future.delayed(const Duration(milliseconds: 200));
      
      // Verifica primeiro se o usuário está logado
      final isLoggedIn = await _preferencesService.getIsLoggedIn();
      debugPrint('🔐 Usuário está logado: $isLoggedIn');
      
      if (!isLoggedIn) {
        debugPrint('ℹ️  Usuário não está logado. Atualização do dispositivo não necessária.');
        return;
      }
      
      // Tenta buscar o token
      final accessToken = await getSavedToken();
      
      if (accessToken == null || accessToken.isEmpty) {
        debugPrint('⚠️  Token não encontrado na primeira tentativa.');
        debugPrint('💡 Tentando novamente em 1 segundo...');
        
        // Aguarda mais tempo e tenta novamente
        await Future.delayed(const Duration(seconds: 1));
        
        final retryToken = await getSavedToken();
        if (retryToken == null || retryToken.isEmpty) {
          debugPrint('❌ Token ainda não disponível após retry.');
          debugPrint('💡 Isso pode indicar que os dados não foram salvos corretamente.');
          return;
        }
        
        debugPrint('✅ Token encontrado após retry. Atualizando dispositivo...');
        await _updateDevice(retryToken);
      } else {
        debugPrint('✅ Token encontrado. Atualizando dispositivo...');
        await _updateDevice(accessToken);
      }
    } catch (e, stackTrace) {
      debugPrint('⚠️  Erro ao atualizar dispositivo: $e');
      debugPrint('🔍 Stack Trace: $stackTrace');
    }
  }

  // Método privado para atualizar informações do dispositivo
  Future<void> _updateDevice(String accessToken) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📱 ATUALIZANDO INFORMAÇÕES DO DISPOSITIVO');
      debugPrint('═══════════════════════════════════════════');

      final devicePayload = await DeviceService.getDeviceRegistrationPayload();
      if (devicePayload == null) {
        debugPrint(
          'ℹ️ PUT dispositivo omitido — só Android/iOS são aceites pela API.',
        );
        return;
      }

      final url = ApiConstants.deviceEndpoint;
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

      final payload = Map<String, dynamic>.from(devicePayload);

      // Log do envio
      debugPrint('📤 ENVIANDO DADOS DO DISPOSITIVO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🌐 Endpoint: $url');
      debugPrint('📋 Método: PUT');
      debugPrint('🔐 Headers:');
      debugPrint('   - Authorization: Bearer ${accessToken.substring(0, 20)}...');
      debugPrint('   - Content-Type: application/json');
      debugPrint('   - Accept: application/json');
      debugPrint('');
      debugPrint('📦 Payload (JSON):');
      final payloadJson = json.encode(payload);
      debugPrint(payloadJson);
      debugPrint('');
      debugPrint('📋 Payload (detalhado):');
      debugPrint('   - device_uuid: ${payload['device_uuid']}');
      debugPrint('   - device_type: ${payload['device_type']}');
      debugPrint('   - push_token: ${payload['push_token']}');
      debugPrint('   - device_os_version: ${payload['device_os_version']}');
      debugPrint('');
      debugPrint('⏰ Enviando requisição...');

      final startTime = DateTime.now();
      final response = await _client
          .put(
            Uri.parse(url),
            headers: headers,
            body: payloadJson,
          )
          .timeout(const Duration(seconds: 10));
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      // Log da resposta
      debugPrint('');
      debugPrint('📥 RESPOSTA RECEBIDA');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('⏱️  Tempo de resposta: ${duration.inMilliseconds}ms');
      debugPrint('📊 Status Code: ${response.statusCode}');
      debugPrint('📄 Response Body (JSON):');
      debugPrint(response.body);
      debugPrint('');

      if (response.statusCode == 200) {
        try {
          final responseData = json.decode(response.body) as Map<String, dynamic>;
          debugPrint('✅ Status: Sucesso');
          debugPrint('📋 Resposta (detalhada):');
          
          if (responseData['success'] != null) {
            debugPrint('   - success: ${responseData['success']}');
          }
          
          if (responseData['message'] != null) {
            debugPrint('   - message: ${responseData['message']}');
          }
          
          if (responseData['data'] != null) {
            debugPrint('   - data:');
            final deviceData = responseData['data'] as Map<String, dynamic>;
            deviceData.forEach((key, value) {
              debugPrint('      🔑 $key: $value');
            });
          } else {
            debugPrint('   - data: null');
          }
          
          // Mostra todos os campos da resposta caso tenha outros
          responseData.forEach((key, value) {
            if (key != 'success' && key != 'message' && key != 'data') {
              debugPrint('   - $key: $value');
            }
          });
        } catch (parseError) {
          debugPrint('⚠️  Erro ao decodificar JSON da resposta');
          debugPrint('❌ Erro: $parseError');
          debugPrint('📄 Resposta bruta: ${response.body}');
        }
      } else if (response.statusCode == 401) {
        debugPrint('❌ Status: Não Autorizado (401)');
        debugPrint('⚠️  Token inválido ou expirado');
        debugPrint('📄 Resposta completa:');
        debugPrint(response.body);
        
        // Verifica se a mensagem indica token inválido/expirado
        try {
          final responseData = json.decode(response.body) as Map<String, dynamic>;
          final message = responseData['message'] as String? ?? '';
          if (message.contains('Token inválido') || 
              message.contains('Token expirado') ||
              message.contains('expirado') ||
              message.contains('inválido')) {
            debugPrint('🚨 Token inválido/expirado detectado! Fazendo logout automático...');
            await _handleUnauthorized();
          }
        } catch (e) {
          // Se não conseguir decodificar, assume que é 401 e faz logout
          debugPrint('🚨 Erro 401 detectado! Fazendo logout automático...');
          await _handleUnauthorized();
        }
      } else {
        debugPrint('❌ Status: Erro');
        debugPrint('⚠️  Status code: ${response.statusCode}');
        debugPrint('📄 Resposta completa:');
        debugPrint(response.body);
        // Não falha o login se a atualização do dispositivo falhar
      }
      debugPrint('═══════════════════════════════════════════');
      debugPrint('');
    } catch (e, stackTrace) {
      debugPrint('');
      debugPrint('❌ ERRO AO ATUALIZAR DISPOSITIVO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('⚠️  (Este erro não bloqueia o login)');
      debugPrint('❌ Tipo: ${e.runtimeType}');
      debugPrint('❌ Mensagem: $e');
      debugPrint('🔍 Stack Trace: $stackTrace');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('');
      // Não relança o erro para não bloquear o login
    }
  }


  // Método para obter o access token salvo
  Future<String?> getSavedToken() async {
    try {
      // Garante que o PreferencesService está inicializado
      await _preferencesService.init();
      
      final userData = await _preferencesService.getUserData();

      if (userData == null || userData.isEmpty) {
        debugPrint('⚠️  getUserData retornou null ou vazio');
        return null;
      }

      try {
        final data = json.decode(userData) as Map<String, dynamic>;
        
        // Tenta buscar o token em diferentes formatos para compatibilidade
        String? token = data['access_token'] as String?;
        
        // Se não encontrar, tenta outros formatos possíveis
        if (token == null || token.isEmpty) {
          token = data['bearer'] as String?;
        }
        
        if (token == null || token.isEmpty) {
          token = data['token'] as String?;
        }
        
        if (token == null || token.isEmpty) {
          debugPrint('⚠️  Token não encontrado nos dados salvos');
          debugPrint('📋 Chaves disponíveis: ${data.keys.toList()}');
          debugPrint('💡 Tentando buscar em formato antigo...');
          
          // Tenta buscar em uma estrutura aninhada
          if (data['session'] != null) {
            final session = data['session'];
            if (session is Map<String, dynamic>) {
              token = session['access_token'] as String? ?? 
                     session['bearer'] as String? ??
                     session['token'] as String?;
            } else if (session is String) {
              // Se session for uma string, pode ser o token
              token = session;
            }
          }
        }
        
        if (token == null || token.isEmpty) {
          debugPrint('❌ Token não encontrado em nenhum formato');
          debugPrint('📋 Estrutura completa dos dados (primeiros níveis):');
          data.forEach((key, value) {
            if (value is Map) {
              debugPrint('   $key: Map com ${value.length} chaves');
            } else if (value is String && value.length > 50) {
              debugPrint('   $key: String (${value.length} caracteres) - ${value.substring(0, 30)}...');
            } else {
              final valueStr = value.toString();
              debugPrint('   $key: ${value.runtimeType} = ${valueStr.length > 100 ? valueStr.substring(0, 100) + '...' : valueStr}');
            }
          });
          return null;
        }
        
        debugPrint('✅ Token encontrado! (formato: ${data.containsKey('access_token') ? 'access_token' : data.containsKey('bearer') ? 'bearer' : 'outro'})');
        
        // Se encontrou o token em formato antigo, migra para o formato novo
        if (!data.containsKey('access_token') && token.isNotEmpty) {
          debugPrint('🔄 Migrando token para formato novo...');
          final updatedData = {
            ...data,
            'access_token': token,
          };
          await _preferencesService.setUserData(json.encode(updatedData));
          debugPrint('✅ Migração concluída');
        }
        
        return token;
      } catch (parseError) {
        debugPrint('❌ ERRO ao decodificar JSON dos dados salvos: $parseError');
        debugPrint('📄 Dados brutos (primeiros 200 caracteres): ${userData.substring(0, userData.length > 200 ? 200 : userData.length)}');
        return null;
      }
    } catch (e, stackTrace) {
      debugPrint('❌ ERRO AO BUSCAR TOKEN SALVO: $e');
      debugPrint('🔍 Stack Trace: $stackTrace');
      return null;
    }
  }

  /// Valida o token com a API (método público)
  Future<Map<String, dynamic>?> validateToken(String accessToken) async {
    return await _validateToken(accessToken);
  }

  /// Atualiza os dados do usuário em background sem mostrar loading
  /// Usa o token salvo para buscar dados atualizados da API via /api/auth/me
  /// Sempre chama este método após login e após qualquer ação (feedback, quiz, desafio)
  Future<void> refreshUserData() async {
    try {
      // Verifica primeiro se o usuário está logado
      await _preferencesService.init();
      final isLoggedIn = await _preferencesService.getIsLoggedIn();
      
      if (!isLoggedIn) {
        return;
      }
      
      // Busca o token salvo
      final accessToken = await getSavedToken();
      
      if (accessToken == null) {
        return;
      }
      
      // Busca dados atualizados do usuário via /api/auth/me
      final userDataResponse = await _getUserDataSilent(accessToken);

      if (userDataResponse != null && userDataResponse['success']) {
        final userDataComplete = userDataResponse['data'] as Map<String, dynamic>;
        
        // Atualiza apenas os dados do usuário, mantendo o token e outras informações
        final currentData = await _preferencesService.getUserDataMap();
        
        if (currentData != null) {
          // Mantém o token e outras informações de sessão
          final updatedData = {
            ...currentData,
            'usuario': userDataComplete, // Atualiza apenas os dados do usuário
          };
          
          await _preferencesService.setUserData(json.encode(updatedData));
        }
      }
    } catch (e) {
      // Silenciosamente ignora erros para não interromper a experiência do usuário
    }
  }

  // Método privado para buscar dados do usuário via GET /api/auth/me
  // Retorna os dados completos incluindo: ouro, diamante, pontuacao, nivel
  Future<Map<String, dynamic>?> _getUserDataSilent(String accessToken) async {
    try {
      final url = ApiConstants.meEndpoint; // GET /api/auth/me
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

      final response = await _client
          .get(
            Uri.parse(url),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        try {
          final userData = json.decode(response.body) as Map<String, dynamic>;
          return userData;
        } catch (parseError) {
          return null;
        }
      } else if (response.statusCode == 401) {
        // Token inválido/expirado - faz logout silencioso
        await _handleUnauthorized();
        return null;
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  /// Método privado para lidar com erro 401 (não autorizado)
  /// Limpa a sessão e notifica que logout é necessário
  Future<void> _handleUnauthorized() async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚨 TRATANDO ERRO 401 - TOKEN INVÁLIDO/EXPIRADO');
      debugPrint('═══════════════════════════════════════════');
      
      // Limpa dados locais sem chamar a API de logout (já que o token está inválido)
      await _preferencesService.clearUserData();
      await _preferencesService.setLoggedIn(false);
      
      debugPrint('💾 Dados locais limpos');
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

  Future<void> logout() async {
    try {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚪 INICIANDO PROCESSO DE LOGOUT');
      debugPrint('═══════════════════════════════════════════');

      // Obter o token antes de limpar os dados
      final accessToken = await getSavedToken();

      if (accessToken != null) {
        debugPrint('🔑 Token encontrado, fazendo logout na API...');
        
        // Fazer logout na API
        final logoutSuccess = await _performLogout(accessToken);
        
        if (logoutSuccess) {
          debugPrint('✅ Logout realizado com sucesso na API');
        } else {
          debugPrint('⚠️ Falha ao fazer logout na API, mas continuando...');
        }
      } else {
        debugPrint('⚠️ Token não encontrado, pulando logout na API');
      }

      // Limpar dados locais independentemente do resultado da API
      await _preferencesService.clearUserData();
      await _preferencesService.setLoggedIn(false);
      
      debugPrint('💾 Dados locais limpos com sucesso');
      debugPrint('═══════════════════════════════════════════');
    } catch (e) {
      debugPrint('❌ Erro ao fazer logout: $e');
      // Mesmo com erro, limpa os dados locais
      await _preferencesService.clearUserData();
      await _preferencesService.setLoggedIn(false);
    }
  }

  // Método privado para fazer logout na API
  Future<bool> _performLogout(String accessToken) async {
    try {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚪 FAZENDO LOGOUT NA API');
      debugPrint('═══════════════════════════════════════════');

      final url = ApiConstants.logoutEndpoint;
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

      debugPrint('🌐 Endpoint: $url');
      debugPrint('📋 Método: POST');
      debugPrint('⏰ Enviando requisição...');

      final startTime = DateTime.now();
      final response = await _client
          .post(
            Uri.parse(url),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      debugPrint('⏱️  Tempo de resposta: ${duration.inMilliseconds}ms');
      debugPrint('📊 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        try {
          final logoutData = json.decode(response.body) as Map<String, dynamic>;
          debugPrint('✅ Logout realizado com sucesso na API');
          debugPrint('📄 Resposta: ${json.encode(logoutData)}');
          return true;
        } catch (parseError) {
          debugPrint('⚠️  Erro ao decodificar JSON: $parseError');
          debugPrint('📄 Resposta bruta: ${response.body}');
          // Considera sucesso se o status code é 200
          return true;
        }
      } else {
        debugPrint('❌ ERRO! Status code: ${response.statusCode}');
        debugPrint('📄 Resposta: ${response.body}');
        return false;
      }
    } catch (e, stackTrace) {
      debugPrint('❌ ERRO NA REQUISIÇÃO DE LOGOUT');
      debugPrint('❌ Tipo: ${e.runtimeType}');
      debugPrint('❌ Mensagem: $e');
      debugPrint('🔍 Stack Trace: $stackTrace');
      return false;
    }
  }
}
