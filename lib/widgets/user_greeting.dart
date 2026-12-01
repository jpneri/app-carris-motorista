import 'package:flutter/material.dart';
import '../services/preferences_service.dart';

class UserGreeting extends StatelessWidget {
  final TextStyle? style;
  
  const UserGreeting({
    super.key,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    final defaultStyle = style ?? const TextStyle(
      fontFamily: 'Inter',
      fontSize: 16,
      fontWeight: FontWeight.w500,
      color: Colors.black54,
    );

    return FutureBuilder<String>(
      future: _getUserName(),
      builder: (context, snapshot) {
        final userName = snapshot.data ?? 'Usuário';
        return Text(
          'Olá, $userName 👋',
          style: defaultStyle,
        );
      },
    );
  }

  Future<String> _getUserName() async {
    try {
      final preferencesService = PreferencesService();
      final userInfo = await preferencesService.getUserInfo();
      
      if (userInfo != null) {
        // Tenta obter o primeiro nome do campo 'nome'
        final nome = userInfo['nome'] as String?;
        if (nome != null && nome.isNotEmpty) {
          // Pega apenas o primeiro nome (antes do espaço, se houver)
          final primeiroNome = nome.split(' ').first;
          return primeiroNome;
        }
      }
    } catch (e) {
      debugPrint('Erro ao obter nome do usuário: $e');
    }
    
    return 'Usuário';
  }
}



















