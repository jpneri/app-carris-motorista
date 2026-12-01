import 'package:flutter/material.dart';

/// Serviço global para gerenciar o estado de autenticação
/// Notifica quando o usuário precisa fazer login novamente
class AuthStateService {
  static final ValueNotifier<bool> _logoutRequired = ValueNotifier<bool>(false);
  
  /// Notifica que o logout é necessário (token inválido/expirado)
  static void requireLogout() {
    _logoutRequired.value = !_logoutRequired.value;
  }
  
  /// Escuta quando logout é necessário
  static void addLogoutListener(VoidCallback listener) {
    _logoutRequired.addListener(listener);
  }
  
  /// Remove listener de logout
  static void removeLogoutListener(VoidCallback listener) {
    _logoutRequired.removeListener(listener);
  }
}



















