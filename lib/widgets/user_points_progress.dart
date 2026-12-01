import 'package:flutter/material.dart';
import '../services/preferences_service.dart';
import '../services/global_refresh_service.dart';
import 'user_points_text.dart';

/// Widget que exibe informações de progresso de pontos do usuário
class UserPointsProgress extends StatefulWidget {
  final TextStyle? remainingPointsStyle;
  final TextStyle? objectiveStyle;
  final Color? progressBarColor;
  final Color? progressBarBackgroundColor;
  final double progressBarHeight;

  const UserPointsProgress({
    super.key,
    this.remainingPointsStyle,
    this.objectiveStyle,
    this.progressBarColor,
    this.progressBarBackgroundColor,
    this.progressBarHeight = 15.0,
  });

  @override
  State<UserPointsProgress> createState() => _UserPointsProgressState();
}

class _UserPointsProgressState extends State<UserPointsProgress> {
  Map<String, dynamic>? _progressInfo;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Escuta notificações globais de refresh
    globalRefreshNotifier.addListener(_onGlobalRefresh);
    _loadProgressInfo();
  }

  @override
  void dispose() {
    globalRefreshNotifier.removeListener(_onGlobalRefresh);
    super.dispose();
  }

  void _onGlobalRefresh() {
    debugPrint('🔄 UserPointsProgress: Notificação global de refresh recebida');
    _loadProgressInfo();
  }

  Future<void> _loadProgressInfo() async {
    try {
      final preferencesService = PreferencesService();
      final info = await preferencesService.getPointsProgressInfo();
      if (mounted) {
        setState(() {
          _progressInfo = info;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar informações de progresso: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _progressInfo == null) {
      return const SizedBox.shrink();
    }

    final objective = _progressInfo!['objective'] as int;
    final progress = _progressInfo!['progress'] as double;

    return Column(
      children: [
        // Barra de progresso
        SizedBox(
          height: widget.progressBarHeight,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5.0),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor:
                  widget.progressBarBackgroundColor ?? const Color(0xFFD9D1C2),
              valueColor: AlwaysStoppedAnimation<Color>(
                widget.progressBarColor ?? const Color(0xFF2ECC71),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10.0),
        // Textos inferiores
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const UserPointsText(),
            Text(
              'Objetivo $objective',
              style: widget.objectiveStyle ??
                  const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: Color(0xFF888888),
                  ),
            ),
          ],
        ),
      ],
    );
  }

  /// Método público para atualizar os dados
  Future<void> refresh() async {
    await _loadProgressInfo();
  }
}

/// Widget que exibe apenas os pontos restantes
class UserRemainingPoints extends StatefulWidget {
  final TextStyle? style;

  const UserRemainingPoints({
    super.key,
    this.style,
  });

  @override
  State<UserRemainingPoints> createState() => _UserRemainingPointsState();
}

class _UserRemainingPointsState extends State<UserRemainingPoints> {
  int _remainingPoints = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Escuta notificações globais de refresh
    globalRefreshNotifier.addListener(_onGlobalRefresh);
    _loadRemainingPoints();
  }

  @override
  void dispose() {
    globalRefreshNotifier.removeListener(_onGlobalRefresh);
    super.dispose();
  }

  void _onGlobalRefresh() {
    debugPrint(
        '🔄 UserRemainingPoints: Notificação global de refresh recebida');
    _loadRemainingPoints();
  }

  Future<void> _loadRemainingPoints() async {
    try {
      final preferencesService = PreferencesService();
      final remaining = await preferencesService.getRemainingPoints();
      if (mounted) {
        setState(() {
          _remainingPoints = remaining;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar pontos restantes: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox.shrink();
    }

    return Text(
      _remainingPoints.toString(),
      style: widget.style ??
          const TextStyle(
            fontFamily: 'Inter',
            fontSize: 28,
            fontWeight: FontWeight.w600,
            color: Color(0xFF333333),
          ),
    );
  }

  /// Método público para atualizar os dados
  Future<void> refresh() async {
    await _loadRemainingPoints();
  }
}
