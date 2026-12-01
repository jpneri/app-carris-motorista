import 'package:flutter/material.dart';
import '../services/preferences_service.dart';
import '../services/global_refresh_service.dart';
import 'points_display.dart';

class UserPointsDisplay extends StatefulWidget {
  final Color textColor;
  final double iconSize;
  final double fontSize;
  final VoidCallback? onTap;

  const UserPointsDisplay({
    super.key,
    this.textColor = const Color(0xFF333333),
    this.iconSize = 16,
    this.fontSize = 14,
    this.onTap,
  });

  @override
  State<UserPointsDisplay> createState() => _UserPointsDisplayState();
}

class _UserPointsDisplayState extends State<UserPointsDisplay> {
  int _refreshKey = 0; // Chave para forçar recriação do Future
  Future<Map<String, dynamic>?>? _pointsFuture; // Cache do Future

  @override
  void initState() {
    super.initState();
    // Escuta notificações globais de refresh
    globalRefreshNotifier.addListener(_onGlobalRefresh);
    // Inicializa o Future
    _pointsFuture = _getUserPoints();
  }

  @override
  void dispose() {
    globalRefreshNotifier.removeListener(_onGlobalRefresh);
    super.dispose();
  }

  void _onGlobalRefresh() {
    // Aguarda um pouco para garantir que os dados foram salvos
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        // Incrementa a chave e recria o Future
        setState(() {
          _refreshKey++;
          _pointsFuture = _getUserPoints(); // Recria o Future
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      key: ValueKey<int>(_refreshKey), // Usa a chave para forçar recriação
      future: _pointsFuture, // Usa o Future em cache
      builder: (context, snapshot) {
        // ouro = moedas amarelas (ouro) -> estelaValue
        // diamante = moedas prata (cinza) -> diamanteValue
        final ouro = snapshot.data?['ouro'] ?? 0;
        final diamante = snapshot.data?['diamante'] ?? 0;

        return PointsDisplay(
          estelaValue: ouro.toString(),
          diamanteValue: diamante.toString(),
          textColor: widget.textColor,
          iconSize: widget.iconSize,
          fontSize: widget.fontSize,
          onTap: widget.onTap,
        );
      },
    );
  }

  Future<Map<String, dynamic>?> _getUserPoints() async {
    try {
      final preferencesService = PreferencesService();
      await preferencesService.init(); // Garante que está inicializado
      
      final userInfo = await preferencesService.getUserInfo();

      if (userInfo != null) {
        final ouro = userInfo['ouro'] ?? 0;
        final diamante = userInfo['diamante'] ?? 0;
        
        return {
          'ouro': ouro,
          'diamante': diamante,
        };
      }
    } catch (e) {
      // Silenciosamente ignora erros
    }

    return {'ouro': 0, 'diamante': 0};
  }
}
