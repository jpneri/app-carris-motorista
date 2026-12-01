import 'package:flutter/material.dart';
import '../services/preferences_service.dart';
import '../services/global_refresh_service.dart';

class UserLevelDisplay extends StatefulWidget {
  final TextStyle? style;

  const UserLevelDisplay({
    super.key,
    this.style,
  });

  @override
  State<UserLevelDisplay> createState() => _UserLevelDisplayState();
}

class _UserLevelDisplayState extends State<UserLevelDisplay> {
  @override
  void initState() {
    super.initState();
    // Escuta notificações globais de refresh
    globalRefreshNotifier.addListener(_onGlobalRefresh);
  }

  @override
  void dispose() {
    globalRefreshNotifier.removeListener(_onGlobalRefresh);
    super.dispose();
  }

  void _onGlobalRefresh() {
    debugPrint('🔄 UserLevelDisplay: Notificação global de refresh recebida');
    setState(() {}); // Força rebuild para atualizar o nível
  }

  @override
  Widget build(BuildContext context) {
    final defaultStyle = widget.style ??
        const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: Color(0xFF666666),
        );

    return FutureBuilder<String>(
      future: _getUserLevel(),
      builder: (context, snapshot) {
        final level = snapshot.data ?? 'NÍVEL 1';
        return Text(
          level,
          style: defaultStyle,
        );
      },
    );
  }

  Future<String> _getUserLevel() async {
    try {
      final preferencesService = PreferencesService();
      final userInfo = await preferencesService.getUserInfo();

      if (userInfo != null) {
        final nivel = userInfo['nivel'] ?? 1;
        return 'NÍVEL $nivel';
      }
    } catch (e) {
      debugPrint('Erro ao obter nível do usuário: $e');
    }

    return 'NÍVEL 1';
  }
}
