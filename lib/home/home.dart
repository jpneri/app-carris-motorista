import 'dart:math';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../widgets/banner_promocao.dart';
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/user_greeting.dart';
import '../widgets/skeleton_loader.dart';
import '../api/auth_service.dart';
import '../api/formacao_service.dart';
import '../api/feedback_service.dart';
import '../api/quiz_service.dart';
import '../api/desafio_service.dart';
import '../services/preferences_service.dart';
import '../services/global_refresh_service.dart';
import '../courses/course_detail_page.dart';
import '../interactions/feedback_detail_page.dart';
import '../interactions/quiz_page.dart';
import '../interactions/desafio_page.dart';

// ValueNotifier para notificar quando a página Home deve recarregar
final ValueNotifier<bool> homePageRefreshNotifier = ValueNotifier<bool>(false);

class InicioPagina extends StatefulWidget {
  final Function(int) onNavigate;

  const InicioPagina({super.key, required this.onNavigate});

  @override
  State<InicioPagina> createState() => _InicioPaginaState();

  /// Método estático para forçar refresh da página Home
  static void refresh() {
    homePageRefreshNotifier.value = !homePageRefreshNotifier.value;
  }
}

class _InicioPaginaState extends State<InicioPagina> {
  @override
  void initState() {
    super.initState();
    // Atualiza dados do usuário em background sem bloquear a UI
    _refreshUserDataInBackground();
  }

  void _refreshUserDataInBackground() async {
    // Verifica se o usuário está logado antes de tentar atualizar dados
    final preferencesService = PreferencesService();
    await preferencesService.init();
    final isLoggedIn = await preferencesService.getIsLoggedIn();

    if (!isLoggedIn) {
      return; // Silenciosamente retorna se não estiver logado
    }

    // Executa em background sem bloquear o carregamento
    Future.microtask(() async {
      final authService = AuthService(http.Client());
      await authService.refreshUserData();
      // Força rebuild para atualizar os widgets que dependem dos dados
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ConteudoInicio(
      onNavigate: widget.onNavigate,
      onRefreshData: _refreshUserDataInBackground,
    );
  }
}

class ConteudoInicio extends StatefulWidget {
  final Function(int) onNavigate;
  final VoidCallback? onRefreshData;

  const ConteudoInicio({
    super.key,
    required this.onNavigate,
    this.onRefreshData,
  });

  @override
  State<ConteudoInicio> createState() => _ConteudoInicioState();
}

class _ConteudoInicioState extends State<ConteudoInicio> {
  List<Map<String, dynamic>> _cursosPreview = [];
  List<Map<String, dynamic>> _interacoesPreview = [];
  bool _isLoadingCursos = true;
  bool _isLoadingInteracoes = true;

  @override
  void initState() {
    super.initState();
    // Escuta notificações de refresh
    homePageRefreshNotifier.addListener(_onRefreshNotified);
    _loadPreviewData();
  }

  @override
  void dispose() {
    homePageRefreshNotifier.removeListener(_onRefreshNotified);
    super.dispose();
  }

  void _onRefreshNotified() {
    debugPrint('🔄 Home: Notificação de refresh recebida');
    _loadPreviewData();
  }

  Future<void> _loadPreviewData() async {
    setState(() {
      _isLoadingCursos = true;
      _isLoadingInteracoes = true;
    });

    // Atualiza pontos e notificações
    await _updatePointsAndNotifications();

    await Future.wait([
      _loadCursosPreview(),
      _loadInteracoesPreview(),
    ]);
  }

  Future<void> _updatePointsAndNotifications() async {
    try {
      // Atualiza dados do usuário (pontos)
      final authService = AuthService(http.Client());
      await authService.refreshUserData();

      // Notifica atualização de pontos e notificações
      GlobalRefreshService.refreshPointsAndNotifications();

      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      debugPrint('❌ Erro ao atualizar pontos e notificações: $e');
    }
  }

  Future<void> _loadCursosPreview() async {
    try {
      final preferencesService = PreferencesService();
      await preferencesService.init();
      final isLoggedIn = await preferencesService.getIsLoggedIn();

      if (!isLoggedIn) {
        setState(() => _isLoadingCursos = false);
        return;
      }

      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      final formacoes = await formacaoService.getFormacoesDisponiveis();

      if (formacoes.isNotEmpty) {
        // Embaralha e pega 5 aleatórios
        final random = Random();
        final shuffled = List<Map<String, dynamic>>.from(formacoes)
          ..shuffle(random);
        final preview = shuffled.take(5).toList();

        setState(() {
          // Mantém os dados originais junto com os convertidos para ter acesso ao ID
          _cursosPreview = preview.map((f) {
            final converted = FormacaoService.convertFormacaoToCardFormat(f);
            return {
              ...converted,
              'original_data': f, // Mantém dados originais para navegação
            };
          }).toList();
          _isLoadingCursos = false;
        });
      } else {
        setState(() => _isLoadingCursos = false);
      }
    } catch (e) {
      debugPrint('Erro ao carregar preview de cursos: $e');
      setState(() => _isLoadingCursos = false);
    }
  }

  Future<void> _loadInteracoesPreview() async {
    setState(() {
      _isLoadingInteracoes = true;
    });

    try {
      final preferencesService = PreferencesService();
      await preferencesService.init();
      final isLoggedIn = await preferencesService.getIsLoggedIn();

      if (!isLoggedIn) {
        debugPrint(
            '⚠️ Usuário não está logado - interações não serão carregadas');
        setState(() {
          _interacoesPreview = [];
          _isLoadingInteracoes = false;
        });
        return;
      }

      final authService = AuthService(http.Client());
      final feedbackService = FeedbackService(http.Client(), authService);
      final quizService = QuizService(http.Client(), authService);
      final desafioService = DesafioService(http.Client(), authService);

      // Busca todos os tipos de interações
      debugPrint('🔄 Carregando interações para preview na home...');
      final feedbacks = await feedbackService.getFeedbackList(porPagina: 20);
      final quizzes = await quizService.getQuizList(porPagina: 20);
      final desafios = await desafioService.getDesafioList(porPagina: 20);

      debugPrint('📊 Interações encontradas:');
      debugPrint('   - Feedbacks: ${feedbacks.length}');
      debugPrint('   - Quizzes: ${quizzes.length}');
      debugPrint('   - Desafios: ${desafios.length}');

      // Prepara listas separadas por tipo
      final feedbacksConvertidos = <Map<String, dynamic>>[];
      final quizzesConvertidos = <Map<String, dynamic>>[];
      final desafiosConvertidos = <Map<String, dynamic>>[];

      // Adiciona feedbacks (usa o método de conversão para obter o valor correto)
      for (var feedback in feedbacks) {
        try {
          final converted =
              FeedbackService.convertFeedbackToCardFormat(feedback);
          feedbacksConvertidos.add({
            'title': feedback['nome'] ?? feedback['titulo'] ?? 'Feedback',
            'subtitle': feedback['subtitulo'] ?? 'Feedback',
            'points': converted['value'] ?? '+0',
            'type': 'feedback',
            'id': feedback['id'],
            'uuid': converted['uuid'] ?? feedback['id']?.toString(),
            'original_data': feedback, // Mantém dados originais para navegação
            'converted_data': converted, // Dados convertidos para exibição
            'imageUrl': converted['icon'], // URL da imagem
            'badge': converted['badge'] as String?, // Badge
            'valueIcon': converted['valueIcon'] as String?, // Ícone da moeda
          });
        } catch (e) {
          debugPrint('❌ Erro ao converter feedback: $e');
          debugPrint('   Feedback data: $feedback');
          // Continua para o próximo feedback
        }
      }

      // Adiciona quizzes (usa o método de conversão para obter o valor correto)
      for (var quiz in quizzes) {
        try {
          final converted = QuizService.convertQuizToCardFormat(quiz);
          final nivel = quiz['nivel'];
          final nivelStr = (nivel != null && nivel.toString().isNotEmpty)
              ? 'Nível: $nivel'
              : null;

          quizzesConvertidos.add({
            'title': quiz['titulo'] ?? 'Quiz',
            'subtitle': quiz['subtitulo'] ?? nivelStr ?? 'Quiz',
            'points': converted['value'] ?? '+0',
            'type': 'quiz',
            'id': quiz['id'],
            'original_data': quiz, // Mantém dados originais para navegação
            'converted_data': converted, // Dados convertidos para exibição
            'imageUrl': converted['icon'], // URL da imagem
            'badge': converted['badge'] as String?, // Badge
            'valueIcon': converted['valueIcon'] as String?, // Ícone da moeda
          });
        } catch (e) {
          debugPrint('❌ Erro ao converter quiz: $e');
          debugPrint('   Quiz data: $quiz');
          // Continua para o próximo quiz
        }
      }

      // Adiciona desafios (usa o método de conversão para obter o valor correto)
      for (var desafio in desafios) {
        try {
          final converted = DesafioService.convertDesafioToCardFormat(desafio);
          desafiosConvertidos.add({
            'title': desafio['nome'] ?? desafio['titulo'] ?? 'Desafio',
            'subtitle': desafio['subtitulo'] ?? 'Desafio',
            'points': converted['value'] ?? '+0',
            'type': 'desafio',
            'id': desafio['id'],
            'original_data': desafio, // Mantém dados originais para navegação
            'converted_data': converted, // Dados convertidos para exibição
            'imageUrl': converted['icon'], // URL da imagem
            'badge': converted['badge'] as String?, // Badge
            'valueIcon': converted['valueIcon'] as String?, // Ícone da moeda
          });
        } catch (e) {
          debugPrint('❌ Erro ao converter desafio: $e');
          debugPrint('   Desafio data: $desafio');
          // Continua para o próximo desafio
        }
      }

      debugPrint('📦 Interações convertidas:');
      debugPrint('   - Feedbacks: ${feedbacksConvertidos.length}');
      debugPrint('   - Quizzes: ${quizzesConvertidos.length}');
      debugPrint('   - Desafios: ${desafiosConvertidos.length}');

      // Pega um aleatório de cada tipo
      final preview = <Map<String, dynamic>>[];
      final random = Random();

      if (feedbacksConvertidos.isNotEmpty) {
        preview.add(
            feedbacksConvertidos[random.nextInt(feedbacksConvertidos.length)]);
        debugPrint('✅ Adicionado feedback ao preview');
      }
      if (quizzesConvertidos.isNotEmpty) {
        preview
            .add(quizzesConvertidos[random.nextInt(quizzesConvertidos.length)]);
        debugPrint('✅ Adicionado quiz ao preview');
      }
      if (desafiosConvertidos.isNotEmpty) {
        preview.add(
            desafiosConvertidos[random.nextInt(desafiosConvertidos.length)]);
        debugPrint('✅ Adicionado desafio ao preview');
      }

      // Embaralha a ordem final
      preview.shuffle(random);

      debugPrint('🎉 Preview final: ${preview.length} interações');
      if (preview.isNotEmpty) {
        debugPrint('📋 Itens no preview:');
        for (var i = 0; i < preview.length; i++) {
          final item = preview[i];
          debugPrint('   ${i + 1}. ${item['type']} - ${item['title']}');
        }
      }

      if (mounted) {
        setState(() {
          _interacoesPreview = preview;
          _isLoadingInteracoes = false;
        });
        debugPrint(
            '✅ Estado atualizado: ${_interacoesPreview.length} itens na lista');
      } else {
        debugPrint('⚠️ Widget não está montado, não atualizando estado');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Erro ao carregar preview de interações: $e');
      debugPrint('📋 Stack trace: $stackTrace');
      if (mounted) {
        setState(() {
          _interacoesPreview = [];
          _isLoadingInteracoes = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.only(top: 30),
          color: const Color(0xFFF4F4F4),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  onTap: () {
                    // Atualiza dados do usuário antes de navegar para o profile
                    widget.onRefreshData?.call();
                    widget.onNavigate(4);
                  },
                  child: const CircleAvatar(
                    radius: 20,
                    backgroundColor: Color(0xFFFFC27D),
                    child: Icon(Icons.person, color: Color(0xFFA62100)),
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
                  widget.onNavigate(5);
                },
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          color: const Color(0xFFF4F4F4),
          child: const Text(
            'Vamos ganhar mais pontos hoje?',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 26,
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              debugPrint('🔄 Pull-to-refresh acionado na Home!');
              // Define estados de loading para mostrar skeletons ANTES de carregar
              if (mounted) {
                setState(() {
                  _isLoadingCursos = true;
                  _isLoadingInteracoes = true;
                });
              }
              // Aguarda um frame para garantir que o setState foi aplicado
              await Future.microtask(() {});
              // Atualiza dados do usuário (pontos e progresso)
              widget.onRefreshData?.call();
              await _loadPreviewData();
            },
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionHeader('Cursos 🔥', () => widget.onNavigate(3)),
                  SizedBox(
                    height: 180,
                    child: _isLoadingCursos
                        ? const HorizontalSkeletonList(itemCount: 5)
                        : _cursosPreview.isEmpty
                            ? const Center(
                                child: Text(
                                  'Nenhum curso disponível',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF999999),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.only(left: 16, right: 6),
                                scrollDirection: Axis.horizontal,
                                itemCount: _cursosPreview.length + 1,
                                itemBuilder: (context, index) {
                                  if (index == _cursosPreview.length) {
                                    return VerTodosCard(
                                      width: 100,
                                      height: 180,
                                      onTap: () => widget.onNavigate(3),
                                    );
                                  }
                                  final curso = _cursosPreview[index];
                                  return GestureDetector(
                                    onTap: () {
                                      _navigateToCourseDetail(curso);
                                    },
                                    child: CourseCard(
                                      title: curso['title'] ?? 'Curso',
                                      subtitle: curso['duration'] ?? '',
                                      imageUrl: curso['image'],
                                      points: '+${curso['points'] ?? 0}',
                                    ),
                                  );
                                },
                              ),
                  ),
                  const SizedBox(height: 15),
                  _buildSectionHeader(
                      'Interações 💪', () => widget.onNavigate(2)),
                  Builder(
                    builder: (context) {
                      debugPrint('🔍 Estado da lista de interações:');
                      debugPrint('   - isLoading: $_isLoadingInteracoes');
                      debugPrint(
                          '   - preview length: ${_interacoesPreview.length}');

                      return SizedBox(
                        height: 180,
                        child: _isLoadingInteracoes
                            ? const HorizontalSkeletonList(itemCount: 5)
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.only(left: 16, right: 6),
                                scrollDirection: Axis.horizontal,
                                itemCount: _interacoesPreview.isEmpty
                                    ? 1
                                    : _interacoesPreview.length + 1,
                                itemBuilder: (context, index) {
                                  debugPrint(
                                      '🔨 Building item $index of ${_interacoesPreview.isEmpty ? 1 : _interacoesPreview.length + 1}');

                                  // Se não há interações, mostra apenas "Ver todos"
                                  if (_interacoesPreview.isEmpty) {
                                    debugPrint(
                                        '   → Mostrando "Ver todos" (lista vazia)');
                                    return VerTodosCard(
                                      width: 100,
                                      height: 180,
                                      onTap: () => widget.onNavigate(2),
                                    );
                                  }
                                  // Se chegou no final da lista, mostra "Ver todos"
                                  if (index == _interacoesPreview.length) {
                                    debugPrint(
                                        '   → Mostrando "Ver todos" (final da lista)');
                                    return VerTodosCard(
                                      width: 100,
                                      height: 180,
                                      onTap: () => widget.onNavigate(2),
                                    );
                                  }
                                  // Mostra o card da interação
                                  final interacao = _interacoesPreview[index];
                                  final convertedData =
                                      interacao['converted_data']
                                          as Map<String, dynamic>?;

                                  debugPrint(
                                      '🎴 Renderizando card de interação $index:');
                                  debugPrint(
                                      '   - Título: ${interacao['title']}');
                                  debugPrint('   - Tipo: ${interacao['type']}');
                                  debugPrint(
                                      '   - ImageUrl: ${interacao['imageUrl']}');
                                  debugPrint(
                                      '   - Points: ${interacao['points']}');
                                  debugPrint(
                                      '   - ValueIcon: ${interacao['valueIcon']}');
                                  debugPrint(
                                      '   - Badge: ${interacao['badge']}');

                                  return GestureDetector(
                                    onTap: () {
                                      _navigateToInteractionDetail(interacao);
                                    },
                                    child: InteractionCard(
                                      title: interacao['title'] ?? 'Interação',
                                      imageUrl:
                                          interacao['imageUrl'] as String?,
                                      value: interacao['points'] ?? '+0',
                                      valueIcon:
                                          interacao['valueIcon'] as String? ??
                                              convertedData?['valueIcon']
                                                  as String? ??
                                              'assets/images/estela.png',
                                      badge: interacao['badge'] as String? ??
                                          convertedData?['badge'] as String?,
                                    ),
                                  );
                                },
                              ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 15),
                    child: BannerPromocao(onNavigate: widget.onNavigate),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _navigateToCourseDetail(Map<String, dynamic> curso) {
    final formacaoId = int.tryParse(curso['id'] ?? '');
    if (formacaoId == null) {
      debugPrint('❌ ID de formação inválido: ${curso['id']}');
      return;
    }

    // Remove 'original_data' se existir, mantendo apenas os dados convertidos
    final formacaoData = Map<String, dynamic>.from(curso);
    formacaoData.remove('original_data');

    Navigator.of(context)
        .push(
      MaterialPageRoute(
        builder: (context) => CourseDetailPage(
          formacaoId: formacaoId,
          formacaoData: formacaoData,
          onNavigate: widget.onNavigate,
        ),
        fullscreenDialog: true,
      ),
    )
        .then((_) {
      // Recarrega preview quando voltar
      _loadPreviewData();
    });
  }

  void _navigateToInteractionDetail(Map<String, dynamic> interacao) {
    final tipo = interacao['type'] as String?;
    final convertedData = interacao['converted_data'] as Map<String, dynamic>?;

    if (tipo == 'feedback') {
      final uuid = interacao['uuid'] as String?;
      if (uuid != null) {
        Navigator.of(context)
            .push(
          MaterialPageRoute(
            builder: (context) => FeedbackDetailPage(
              feedbackUuid: uuid,
              onNavigate: widget.onNavigate,
              pontos: convertedData?['value'] as String?,
              valueIcon: convertedData?['valueIcon'] as String?,
              titulo: interacao['title'] as String?,
              subtitulo: interacao['subtitle'] as String?,
              descricao: convertedData?['description'] as String?,
              imagemUrl: convertedData?['icon'] as String?,
            ),
            fullscreenDialog: true,
          ),
        )
            .then((_) {
          // Recarrega preview quando voltar
          _loadPreviewData();
        });
      }
    } else if (tipo == 'quiz') {
      final quizId = interacao['id']?.toString();
      if (quizId != null) {
        Navigator.of(context)
            .push(
          MaterialPageRoute(
            builder: (context) => QuizPage(
              onNavigate: widget.onNavigate,
              quizId: quizId,
              titulo: interacao['title'] as String?,
              subtitulo: interacao['subtitle'] as String?,
              pontos: convertedData?['value'] as String?,
              valueIcon: convertedData?['valueIcon'] as String?,
              imagemUrl: convertedData?['icon'] as String?,
              instrucoes: convertedData?['instrucoes'] as String?,
            ),
            fullscreenDialog: true,
          ),
        )
            .then((_) {
          // Recarrega preview quando voltar
          _loadPreviewData();
        });
      }
    } else if (tipo == 'desafio') {
      final desafioId = interacao['id']?.toString();
      if (desafioId != null) {
        Navigator.of(context)
            .push(
          MaterialPageRoute(
            builder: (context) => DesafioPage(
              onNavigate: widget.onNavigate,
              desafioId: desafioId,
              titulo: interacao['title'] as String?,
              subtitulo: interacao['subtitle'] as String?,
              pontos: convertedData?['value'] as String?,
              valueIcon: convertedData?['valueIcon'] as String?,
              imagemUrl: convertedData?['icon'] as String?,
              instrucoes: convertedData?['instrucoes'] as String?,
            ),
            fullscreenDialog: true,
          ),
        )
            .then((_) {
          // Recarrega preview quando voltar
          _loadPreviewData();
        });
      }
    }
  }

  Widget _buildSectionHeader(String title, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(left: 8, top: 18, bottom: 8, right: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Color(0xFF333333),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CourseCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final String? imageUrl;
  final String points;

  const CourseCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.imageUrl,
    required this.points,
  });

  @override
  State<CourseCard> createState() => _CourseCardState();
}

class _CourseCardState extends State<CourseCard> {
  bool _imageLoaded = false;
  bool _imageError = false;

  @override
  void initState() {
    super.initState();
    if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty) {
      _checkImage();
    }
  }

  Future<void> _checkImage() async {
    try {
      final image = NetworkImage(widget.imageUrl!);
      final completer = image.resolve(const ImageConfiguration());
      completer.addListener(ImageStreamListener(
        (ImageInfo info, bool synchronousCall) {
          if (mounted) {
            setState(() {
              _imageLoaded = true;
              _imageError = false;
            });
          }
        },
        onError: (exception, stackTrace) {
          if (mounted) {
            setState(() {
              _imageError = true;
              _imageLoaded = false;
            });
          }
        },
      ));
    } catch (e) {
      if (mounted) {
        setState(() {
          _imageError = true;
          _imageLoaded = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasValidImage = widget.imageUrl != null &&
        widget.imageUrl!.isNotEmpty &&
        _imageLoaded &&
        !_imageError;

    return Container(
      width: 160,
      height: 180,
      margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xFFF4F4F4),
      ),
      child: Stack(
        children: [
          // Imagem de fundo
          if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: widget.imageUrl!.startsWith('http')
                  ? Image.network(
                      widget.imageUrl!,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        if (mounted) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              setState(() {
                                _imageError = true;
                                _imageLoaded = false;
                              });
                            }
                          });
                        }
                        return const SizedBox.shrink();
                      },
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) {
                          // Imagem carregada com sucesso
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              setState(() {
                                _imageLoaded = true;
                                _imageError = false;
                              });
                            }
                          });
                          return child;
                        }
                        return const SizedBox.shrink();
                      },
                    )
                  : Image.asset(
                      widget.imageUrl!,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        if (mounted) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              setState(() {
                                _imageError = true;
                                _imageLoaded = false;
                              });
                            }
                          });
                        }
                        return const SizedBox.shrink();
                      },
                    ),
            ),
          // Gradiente escuro na parte inferior (só se imagem carregou)
          if (hasValidImage)
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.8),
                  ],
                  stops: const [0.4, 1.0],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.06),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/images/estela.png',
                          width: 16,
                          height: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          widget.points,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF222222),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  widget.title,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color:
                        hasValidImage ? Colors.white : const Color(0xFF333333),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.access_time,
                        size: 14,
                        color: Color(0xFF3D8FEF),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        widget.subtitle,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF3D8FEF),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class VerTodosCard extends StatelessWidget {
  final VoidCallback onTap;
  final double? width;
  final double? height;

  const VerTodosCard({super.key, required this.onTap, this.width, this.height});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: width,
          height: height ?? 140,
          margin: const EdgeInsets.only(left: 8, right: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: const [
              Text(
                'Ver todos',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 8),
              Icon(Icons.arrow_forward, color: Colors.black87, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class InteractionCard extends StatelessWidget {
  final String title;
  final String? imageUrl;
  final String value;
  final String valueIcon;
  final String? badge;

  const InteractionCard({
    super.key,
    required this.title,
    this.imageUrl,
    required this.value,
    required this.valueIcon,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    const double cardWidth = 160;
    const double cardHeight = 180;
    final hasImage = imageUrl != null &&
        imageUrl!.isNotEmpty &&
        imageUrl != 'assets/images/menu_interacoes.png';

    return Container(
      width: cardWidth,
      height: cardHeight,
      margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Imagem de fundo
          if (hasImage)
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: imageUrl!.startsWith('http')
                  ? Image.network(
                      imageUrl!,
                      width: cardWidth,
                      height: cardHeight,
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
                      imageUrl!,
                      width: cardWidth,
                      height: cardHeight,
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
                borderRadius: BorderRadius.circular(18),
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
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Badge canto superior esquerdo
                    if (badge != null)
                      Flexible(
                        flex: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              fontFamily: 'Inter',
                            ),
                          ),
                        ),
                      )
                    else
                      const SizedBox(width: 48),
                    // Valor de pontos canto superior direito
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              valueIcon,
                              width: 18,
                              height: 18,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                value,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: Color(0xFF222222),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                // Título alinhado à esquerda
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: hasImage ? Colors.white : const Color(0xFF222222),
                    fontFamily: 'Inter',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.left,
                ),
                const SizedBox(
                    height: 4), // espaçamento extra para evitar corte
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ChallengeCard extends StatelessWidget {
  final String title;
  final String points;
  final double progress;
  final IconData icon;
  final Color iconColor;

  const ChallengeCard({
    super.key,
    required this.title,
    required this.points,
    required this.progress,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 3,
                  backgroundColor: Colors.grey[200],
                  valueColor: AlwaysStoppedAnimation<Color>(iconColor),
                ),
              ),
              Icon(icon, size: 20, color: iconColor),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  points,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: iconColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
