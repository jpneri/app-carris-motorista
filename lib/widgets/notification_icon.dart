import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../notifications/notifications_page.dart';
import '../api/notificacoes_service.dart';
import '../api/auth_service.dart';
import '../services/global_refresh_service.dart';

class NotificationIcon extends StatefulWidget {
  final Function(int)? onNavigate;
  final double size;
  final Color iconColor;
  final double iconSize;
  final bool showBadge;

  const NotificationIcon({
    super.key,
    this.onNavigate,
    this.size = 42,
    this.iconColor = const Color(0xFF666666),
    this.iconSize = 25,
    this.showBadge = true,
  });

  @override
  State<NotificationIcon> createState() => _NotificationIconState();
}

class _NotificationIconState extends State<NotificationIcon> {
  int _naoLidas = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Escuta notificações globais de refresh
    globalRefreshNotifier.addListener(_onGlobalRefresh);
    _loadContador();
  }

  @override
  void dispose() {
    globalRefreshNotifier.removeListener(_onGlobalRefresh);
    super.dispose();
  }

  void _onGlobalRefresh() {
    debugPrint('🔄 NotificationIcon: Notificação global de refresh recebida');
    _loadContador();
  }

  Future<void> _loadContador() async {
    try {
      final authService = AuthService(http.Client());
      final notificacoesService =
          NotificacoesService(http.Client(), authService);

      final contador = await notificacoesService.getContadorNaoLidas();

      if (mounted) {
        setState(() {
          _naoLidas = contador ?? 0;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar contador de notificações: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Navegar diretamente para a página de notificações
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const NotificationsPage(),
          ),
        ).then((_) {
          // Recarrega o contador quando volta da página de notificações
          _loadContador();
        });
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: widget.size,
            height: widget.size,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          Icon(
            Icons.notifications_none_outlined,
            color: widget.iconColor,
            size: widget.iconSize,
          ),
          if (widget.showBadge && !_isLoading && _naoLidas > 0)
            Positioned(
              top: 6,
              right: 9,
              child: Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: Color(0xFFFF0000),
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
