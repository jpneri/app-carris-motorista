import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/user_greeting.dart';
import '../widgets/skeleton_loader.dart';
import '../api/quiz_service.dart';
import '../api/auth_service.dart';
import 'package:http/http.dart' as http;
import 'quiz_page.dart';

class AllQuizzesPage extends StatefulWidget {
  final Function(int)? onNavigate;
  final List<Map<String, dynamic>> initialQuizzes;

  const AllQuizzesPage({
    super.key,
    this.onNavigate,
    required this.initialQuizzes,
  });

  @override
  State<AllQuizzesPage> createState() => _AllQuizzesPageState();
}

class _AllQuizzesPageState extends State<AllQuizzesPage> {
  List<Map<String, dynamic>> _quizzes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _quizzes = List.from(widget.initialQuizzes);
    _loadAllQuizzes();
  }

  Future<void> _loadAllQuizzes() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authService = AuthService(http.Client());
      final quizService = QuizService(http.Client(), authService);

      // Carrega mais itens (aumenta por_pagina para pegar todos)
      final records = await quizService.getQuizList(
        pagina: 1,
        porPagina: 100,
      );

      if (records.isNotEmpty) {
        setState(() {
          _quizzes = records
              .map((quiz) => QuizService.convertQuizToCardFormat(quiz))
              .toList();
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar todos os quizzes: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _navigateToQuiz(String quizId, String? titulo, String? subtitulo,
      String? pontos, String? valueIcon, {String? imagemUrl, String? descricao, String? instrucoes}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => QuizPage(
          onNavigate: widget.onNavigate,
          quizId: quizId,
          titulo: titulo,
          subtitulo: subtitulo,
          descricao: descricao,
          pontos: pontos,
          valueIcon: valueIcon,
          imagemUrl: imagemUrl,
          instrucoes: instrucoes,
        ),
        fullscreenDialog: true,
      ),
    );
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
                'Todos os Quizzes',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
            ),
            // Grid de quizzes
            Expanded(
              child: _isLoading
                  ? const GridSkeletonList(itemCount: 6)
                  : _quizzes.isEmpty
                      ? const Center(
                          child: Text(
                            'Nenhum quiz disponível',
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
                            itemCount: _quizzes.length,
                            itemBuilder: (context, index) {
                              final quiz = _quizzes[index];
                              return _buildQuizCard(quiz);
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuizCard(Map<String, dynamic> quiz) {
    return GestureDetector(
      onTap: () {
        _navigateToQuiz(
          quiz['id'].toString(),
          quiz['title'] as String?,
          quiz['subtitle'] as String?,
          quiz['value'] as String?,
          quiz['valueIcon'] as String?,
          imagemUrl: quiz['icon'] as String?,
          descricao: quiz['description'] as String?,
          instrucoes: quiz['instrucoes'] as String?,
        );
      },
      child: Container(
        height: 220,
        decoration: BoxDecoration(
          color: const Color(0xFFF4F4F4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          children: [
            // Badge no canto superior esquerdo
            if (quiz['badge'] != null)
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
                    quiz['badge'] as String,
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
                      quiz['valueIcon'] as String? ??
                          'assets/images/estela.png',
                      width: 16,
                      height: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      quiz['value'] as String? ?? '+0',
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
            // Conteúdo principal - sem ícone, apenas texto
            Padding(
              padding: const EdgeInsets.only(
                  top: 40, left: 12, right: 12, bottom: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  Text(
                    quiz['title'] as String? ?? 'Quiz',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF333333),
                      fontFamily: 'Inter',
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    quiz['subtitle'] as String? ?? '',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF666666),
                      fontFamily: 'Inter',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
