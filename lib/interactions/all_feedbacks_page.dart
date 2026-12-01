import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/user_greeting.dart';
import '../widgets/skeleton_loader.dart';
import '../api/feedback_service.dart';
import '../api/auth_service.dart';
import 'package:http/http.dart' as http;
import 'feedback_detail_page.dart';

class AllFeedbacksPage extends StatefulWidget {
  final Function(int)? onNavigate;
  final List<Map<String, dynamic>> initialFeedbacks;

  const AllFeedbacksPage({
    super.key,
    this.onNavigate,
    required this.initialFeedbacks,
  });

  @override
  State<AllFeedbacksPage> createState() => _AllFeedbacksPageState();
}

class _AllFeedbacksPageState extends State<AllFeedbacksPage> {
  List<Map<String, dynamic>> _feedbacks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _feedbacks = List.from(widget.initialFeedbacks);
    _loadAllFeedbacks();
  }

  Future<void> _loadAllFeedbacks() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authService = AuthService(http.Client());
      final feedbackService = FeedbackService(http.Client(), authService);

      // Carrega mais itens (aumenta por_pagina para pegar todos)
      final records = await feedbackService.getFeedbackList(
        pagina: 1,
        porPagina: 100,
      );

      if (records.isNotEmpty) {
        setState(() {
          _feedbacks = records
              .map((fb) => FeedbackService.convertFeedbackToCardFormat(fb))
              .toList();
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar todos os feedbacks: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF4F4F4),
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Header com botão voltar, logo e notificações
            Container(
              padding: const EdgeInsets.only(top: 30),
              color: const Color(0xFFF4F4F4),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x1A000000),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 20,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    Image.asset(
                      'assets/images/logo_splash.png',
                      width: 100,
                    ),
                    NotificationIcon(onNavigate: widget.onNavigate),
                  ],
                ),
              ),
            ),
            // Saudação e pontos
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
              color: const Color(0xFFF4F4F4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const UserGreeting(),
                  UserPointsDisplay(
                    textColor: Color(0xFF333333),
                    onTap: () {
                      if (widget.onNavigate != null) {
                        widget.onNavigate!(5);
                      }
                    },
                  ),
                ],
              ),
            ),
            // Título
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(
                  top: 15, left: 20, right: 20, bottom: 16),
              color: const Color(0xFFF4F4F4),
              child: const Text(
                'Todos os Feedbacks',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
            ),
            // Grid de feedbacks
            Expanded(
              child: _isLoading
                  ? const GridSkeletonList(itemCount: 6)
                  : _feedbacks.isEmpty
                      ? const Center(
                          child: Text(
                            'Nenhum feedback disponível',
                            style: TextStyle(
                              fontSize: 16,
                              color: Color(0xFF999999),
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              childAspectRatio: 0.75,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                            ),
                            itemCount: _feedbacks.length,
                            itemBuilder: (context, index) {
                              final feedback = _feedbacks[index];
                              return _buildFeedbackCard(feedback);
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedbackCard(Map<String, dynamic> feedback) {
    final imageUrl = feedback['icon'] as String?;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    
    return GestureDetector(
      onTap: () {
        final uuid = feedback['uuid'] as String?;
        if (uuid != null) {
          Navigator.of(context)
              .push(
            MaterialPageRoute(
              builder: (context) => FeedbackDetailPage(
                feedbackUuid: uuid,
                onNavigate: widget.onNavigate,
                pontos: feedback['value'] as String?,
                valueIcon: feedback['valueIcon'] as String?,
                titulo: feedback['title'] as String?,
                subtitulo: feedback['subtitle'] as String?,
                descricao: feedback['description'] as String?,
                imagemUrl: imageUrl,
              ),
              fullscreenDialog: true,
            ),
          )
              .then((_) {
            // Recarrega quando voltar
            _loadAllFeedbacks();
          });
        }
      },
      child: Container(
        height: 220,
        decoration: BoxDecoration(
          color: const Color(0xFFF4F4F4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          children: [
            // Imagem de fundo
            if (hasImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: imageUrl.startsWith('http')
                    ? Image.network(
                        imageUrl,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const SizedBox.shrink();
                        },
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return const SizedBox.shrink();
                        },
                      )
                    : Image.asset(
                        imageUrl,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const SizedBox.shrink();
                        },
                      ),
              ),
            // Gradiente escuro na parte inferior (só se imagem carregou)
            if (hasImage)
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.7),
                    ],
                    stops: const [0.4, 1.0],
                  ),
                ),
              ),
            // Badge NOVO no canto superior esquerdo
            if (feedback['badge'] != null)
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    feedback['badge'] as String,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              ),
            // Ícone de pontos no canto superior direito
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      feedback['valueIcon'] as String? ??
                          'assets/images/estela.png',
                      width: 16,
                      height: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      feedback['value'] as String? ?? '+0',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF333333),
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Conteúdo principal
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  Text(
                    feedback['title'] as String? ?? 'Feedback',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: hasImage
                          ? Colors.white
                          : const Color(0xFF333333),
                      fontFamily: 'Inter',
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    feedback['subtitle'] as String? ?? '',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: hasImage
                          ? Colors.white70
                          : const Color(0xFF666666),
                      fontFamily: 'Inter',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
