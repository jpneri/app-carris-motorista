import 'package:flutter/material.dart';
import '../services/preferences_service.dart';
import '../services/global_refresh_service.dart';

class UserPointsText extends StatefulWidget {
  final TextStyle? style;
  final String suffix;

  const UserPointsText({
    super.key,
    this.style,
    this.suffix = ' pontos acumulados',
  });

  @override
  State<UserPointsText> createState() => _UserPointsTextState();
}

class _UserPointsTextState extends State<UserPointsText> {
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
    debugPrint('🔄 UserPointsText: Notificação global de refresh recebida');
    setState(() {}); // Força rebuild para atualizar a pontuação
  }

  @override
  Widget build(BuildContext context) {
    final defaultStyle = widget.style ??
        const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          color: Color(0xFF888888),
        );

    return FutureBuilder<String>(
      future: _getUserPoints(),
      builder: (context, snapshot) {
        final points = snapshot.data ?? '0${widget.suffix}';
        return Text(
          points,
          style: defaultStyle,
        );
      },
    );
  }

  Future<String> _getUserPoints() async {
    try {
      final preferencesService = PreferencesService();
      final userInfo = await preferencesService.getUserInfo();

      if (userInfo != null) {
        final pontuacao = userInfo['pontuacao'] ?? 0;
        return '$pontuacao${widget.suffix}';
      }
    } catch (e) {
      debugPrint('Erro ao obter pontuação do usuário: $e');
    }

    return '0${widget.suffix}';
  }
}
