import 'package:flutter/material.dart';

class QuickAuth {
  // Método descontinuado - não deve fazer login automático
  // Use o token do usuário já logado através de AuthService.getSavedToken()
  static Future<String?> forceLoginAndGetToken() async {
    debugPrint('⚠️ Este método não é mais suportado');
    debugPrint('💡 Use AuthService.getSavedToken() para obter o token do usuário logado');
    debugPrint('💡 Ou use AuthService.login() com as credenciais do usuário');
    return null;
  }

  // Método descontinuado - não é mais necessário com a nova API
  // O token agora é obtido diretamente através do login
  static Future<String?> getTokenDirectly() async {
    debugPrint('⚠️ Este método não é mais suportado com a nova API');
    debugPrint('💡 Use o método login() do AuthService para obter o token');
    return null;
  }
}
