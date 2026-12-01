import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/user_greeting.dart';
import '../widgets/skeleton_loader.dart';
import '../api/feedback_service.dart';
import '../api/quiz_service.dart';
import '../api/desafio_service.dart';
import '../api/auth_service.dart';
import '../api/feedback_data_manager.dart';
import '../services/global_refresh_service.dart';
import 'feedback_detail_page.dart';
import 'desafio_page.dart';
import 'desafio_equipe_page.dart';
import 'quiz_page.dart';

// ValueNotifier para notificar quando a página de interações deve recarregar
final ValueNotifier<bool> interacoesPageRefreshNotifier =
    ValueNotifier<bool>(false);

class InteracoesPagina extends StatefulWidget {
  final Function(int)? onNavigate;
  const InteracoesPagina({super.key, this.onNavigate});

  @override
  State<InteracoesPagina> createState() => _InteracoesPaginaState();

  /// Método estático para forçar refresh da página de interações
  static void refresh() {
    interacoesPageRefreshNotifier.value = !interacoesPageRefreshNotifier.value;
  }
}

class _InteracoesPaginaState extends State<InteracoesPagina> {
  List<Map<String, dynamic>> _feedbacks = [];
  List<Map<String, dynamic>> _rawFeedbackData = []; // Dados brutos da API
  bool _isLoadingFeedbacks = true;

  List<Map<String, dynamic>> _quizzes = [];
  bool _isLoadingQuizzes = true;

  List<Map<String, dynamic>> _desafios = [];
  bool _isLoadingDesafios = true;

  // Estado de visualização: null = normal, 'feedbacks' = ver todos feedbacks, etc.
  String? _viewMode;
  DateTime? _lastLoadTime;
  bool _isFirstLoad = true;

  @override
  void initState() {
    super.initState();
    // Escuta notificações de refresh
    interacoesPageRefreshNotifier.addListener(_onRefreshNotified);
    _loadAllData();
  }

  @override
  void dispose() {
    interacoesPageRefreshNotifier.removeListener(_onRefreshNotified);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Força recarregamento toda vez que a página é aberta/torna-se visível
    // Mas evita chamadas muito frequentes (mínimo de 1 segundo entre chamadas)
    if (_isFirstLoad) {
      _isFirstLoad = false;
      return; // Primeira chamada já foi feita no initState
    }

    final now = DateTime.now();
    if (_lastLoadTime == null ||
        now.difference(_lastLoadTime!).inSeconds >= 1) {
      debugPrint('🔄 Página de interações aberta - forçando recarregamento...');
      _loadAllData();
    }
  }

  void _onRefreshNotified() {
    debugPrint('🔄 Interações: Notificação de refresh recebida');
    _loadAllData();
  }

  // Método público para forçar refresh (pode ser chamado externamente)
  void forceRefresh() {
    debugPrint('🔄 FORÇANDO REFRESH DE TODOS OS DADOS...');
    _loadAllData();
  }

  // Carrega todos os dados (feedbacks, quizzes e desafios)
  Future<void> _loadAllData() async {
    debugPrint('');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('🔄 INICIANDO CARREGAMENTO DE INTERAÇÕES');
    debugPrint('═══════════════════════════════════════════');
    _lastLoadTime = DateTime.now();

    // Atualiza pontos e notificações
    await _updatePointsAndNotifications();

    await Future.wait([
      _loadFeedbacks(),
      _loadQuizzes(),
      _loadDesafios(),
    ]);
    debugPrint('✅ Carregamento de interações concluído');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('');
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

  // Método para obter dados brutos de um feedback específico
  Map<String, dynamic>? getFeedbackDataByIndex(int index) {
    if (index >= 0 && index < _rawFeedbackData.length) {
      return _rawFeedbackData[index];
    }
    return null;
  }

  // Método para obter ID de um feedback específico
  String? getFeedbackUuidByIndex(int index) {
    final feedback = getFeedbackDataByIndex(index);
    // Mantém compatibilidade: retorna id como string (uuid)
    final id = feedback?['id'];
    return id?.toString();
  }

  // Método para obter todos os IDs dos feedbacks
  List<String> getAllFeedbackUuids() {
    return _rawFeedbackData
        .map((feedback) {
          final id = feedback['id'];
          return id?.toString() ?? '';
        })
        .where((id) => id.isNotEmpty)
        .toList();
  }

  Future<void> _loadFeedbacks() async {
    setState(() {
      _isLoadingFeedbacks = true;
    });

    try {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚀 BUSCANDO FEEDBACKS ATUALIZADOS...');
      debugPrint('🕒 Timestamp: ${DateTime.now().toIso8601String()}');

      // Usa o token do usuário já logado
      debugPrint('🔑 Buscando token do usuário logado...');
      final authService = AuthService(http.Client());
      final savedToken = await authService.getSavedToken();

      if (savedToken != null) {
        debugPrint('✅ Token encontrado: ${savedToken.substring(0, 20)}...');
        final success = await _loadFeedbacksWithToken(savedToken);

        if (success) {
          debugPrint('✅ Feedbacks carregados com sucesso!');
          setState(() {
            _isLoadingFeedbacks = false;
          });
          return;
        } else {
          debugPrint('❌ Falha ao carregar feedbacks com o token');
        }
      } else {
        debugPrint('❌ Token não encontrado. Usuário não está logado.');
      }

      // Se chegou aqui, não conseguiu carregar feedbacks
      debugPrint('❌ Não foi possível carregar feedbacks');
      setState(() {
        _isLoadingFeedbacks = false;
      });
    } catch (e) {
      debugPrint('❌ Erro ao carregar feedbacks: $e');
      setState(() {
        _isLoadingFeedbacks = false;
      });
    }
  }

  Future<bool> _loadFeedbacksWithToken(String token) async {
    try {
      final authService = AuthService(http.Client());
      final feedbackService = FeedbackService(http.Client(), authService);

      final records = await feedbackService.getFeedbackList();

      if (records.isNotEmpty) {
        // Capturar dados brutos
        _rawFeedbackData = List.from(records);

        // Extrair IDs para salvar (usando id em vez de uuid)
        final ids = _rawFeedbackData
            .map((feedback) => feedback['id'].toString())
            .toList();

        // Salvar dados usando o FeedbackDataManager (mantém compatibilidade)
        await FeedbackDataManager.saveFeedbackUuids(ids);
        await FeedbackDataManager.saveFeedbackData(_rawFeedbackData);

        // Converter para formato dos cards
        setState(() {
          _feedbacks = records
              .map((fb) => FeedbackService.convertFeedbackToCardFormat(fb))
              .toList();
          _isLoadingFeedbacks = false;
        });

        debugPrint('🎉 ${_feedbacks.length} feedbacks processados e exibidos!');
        return true;
      }

      setState(() {
        _isLoadingFeedbacks = false;
      });
      return false;
    } catch (e) {
      debugPrint('❌ Erro ao carregar feedbacks: $e');
      setState(() {
        _isLoadingFeedbacks = false;
      });
      return false;
    }
  }

  // Carrega quizzes da API
  Future<void> _loadQuizzes() async {
    setState(() {
      _isLoadingQuizzes = true;
    });

    try {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚀 BUSCANDO QUIZZES ATUALIZADOS...');
      debugPrint('🕒 Timestamp: ${DateTime.now().toIso8601String()}');

      final authService = AuthService(http.Client());
      final savedToken = await authService.getSavedToken();

      if (savedToken != null) {
        debugPrint('✅ Token encontrado: ${savedToken.substring(0, 20)}...');
        final quizService = QuizService(http.Client(), authService);

        final records = await quizService.getQuizList();

        setState(() {
          _quizzes = records
              .map((quiz) => QuizService.convertQuizToCardFormat(quiz))
              .toList();
          _isLoadingQuizzes = false;
        });

        debugPrint('✅ ${_quizzes.length} quizzes carregados com sucesso!');
      } else {
        debugPrint('❌ Token não encontrado. Usuário não está logado.');
        setState(() {
          _isLoadingQuizzes = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar quizzes: $e');
      setState(() {
        _isLoadingQuizzes = false;
      });
    }
  }

  // Carrega desafios da API
  Future<void> _loadDesafios() async {
    setState(() {
      _isLoadingDesafios = true;
    });

    try {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚀 BUSCANDO DESAFIOS ATUALIZADOS...');
      debugPrint('🕒 Timestamp: ${DateTime.now().toIso8601String()}');

      final authService = AuthService(http.Client());
      final savedToken = await authService.getSavedToken();

      if (savedToken != null) {
        debugPrint('✅ Token encontrado: ${savedToken.substring(0, 20)}...');
        final desafioService = DesafioService(http.Client(), authService);

        final records = await desafioService.getDesafioList();

        setState(() {
          _desafios = records
              .map((desafio) =>
                  DesafioService.convertDesafioToCardFormat(desafio))
              .toList();
          _isLoadingDesafios = false;
        });
      } else {
        debugPrint('❌ Token não encontrado. Usuário não está logado.');
        setState(() {
          _isLoadingDesafios = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar desafios: $e');
      setState(() {
        _isLoadingDesafios = false;
      });
    }
  }

  void _navigateToDesafio(String desafioId, String? titulo, String? subtitulo,
      String? pontos, String? valueIcon, {String? imagemUrl, String? descricao, String? instrucoes, String? tipoQuantidadePessoas, bool? isGrupo, String? dataExpiracao}) {
    // Verifica se é desafio em equipe (diferente de "Individual")
    final isDesafioEquipe = tipoQuantidadePessoas != null && 
                            tipoQuantidadePessoas != 'Individual' &&
                            tipoQuantidadePessoas.isNotEmpty;
    
    if (isDesafioEquipe || (isGrupo == true)) {
      // Navega para tela de desafio em equipe
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => DesafioEquipePage(
            onNavigate: widget.onNavigate,
            desafioId: desafioId,
            titulo: titulo,
            subtitulo: subtitulo,
            descricao: descricao,
            pontos: pontos,
            valueIcon: valueIcon,
            imagemUrl: imagemUrl,
            instrucoes: instrucoes,
            tipoQuantidadePessoas: tipoQuantidadePessoas,
            dataExpiracao: dataExpiracao,
          ),
          fullscreenDialog: true,
        ),
      );
    } else {
      // Navega para tela de desafio individual (padrão)
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => DesafioPage(
            onNavigate: widget.onNavigate,
            desafioId: desafioId,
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
  }

  void _navigateToQuiz(String quizId, String? titulo, String? subtitulo,
      String? pontos, String? valueIcon, {String? imagemUrl, String? descricao, String? instrucoes}) {
    Navigator.of(context)
        .push(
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
    )
        .then((_) {
      // Recarrega quizzes quando voltar da página de detalhes
      _loadQuizzes();
    });
  }

  Widget buildSectionWithHorizontalList(
      String title, List<Map<String, dynamic>> items,
      {bool isLoading = false}) {
    return Builder(
      builder: (context) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.black,
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Mostra skeleton se estiver carregando
            if (isLoading)
              const HorizontalInteractionSkeletonList(itemCount: 3)
            else
              SizedBox(
                height: 180, // aumentado para evitar overflow
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: items.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, i) {
                    // Se for o último item, mostrar "Ver todos"
                    if (i == items.length) {
                      return Padding(
                        padding: const EdgeInsets.only(left: 12, right: 16),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              // Altera o estado para mostrar a listagem completa
                              setState(() {
                                if (title == 'Feedbacks') {
                                  _viewMode = 'feedbacks';
                                } else if (title == 'Quizzes') {
                                  _viewMode = 'quizzes';
                                } else if (title == 'Desafios') {
                                  _viewMode = 'desafios';
                                }
                              });
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              width: 80,
                              height:
                                  180, // Altura explícita para área de toque maior
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const Text(
                                    'Ver todos',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF222222),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Icon(Icons.arrow_forward,
                                      color: Color(0xFF222222), size: 22),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final item = items[i];
                    // Usa o onTap que já vem configurado no item
                    final onTap = item['onTap'];
                    return _InteractionHorizontalCard(
                      iconPath: item['icon'],
                      title: item['title'],
                      subtitle: item['subtitle'],
                      value: item['value'],
                      valueIcon: item['valueIcon'],
                      badge: item['badge'],
                      onTap: onTap,
                    );
                  },
                ),
              ),
          ],
        );
      },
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

    // Feedbacks carregados da API
    final minhasInteracoes = _feedbacks.map((fb) {
      // Adiciona onTap para navegar para a página de detalhes do feedback
      fb['onTap'] = () {
        final uuid = fb['uuid'] as String?;
        if (uuid != null) {
          Navigator.of(context)
              .push(
            MaterialPageRoute(
              builder: (context) => FeedbackDetailPage(
                feedbackUuid: uuid,
                onNavigate: widget.onNavigate,
                pontos: fb['value'] as String?,
                valueIcon: fb['valueIcon'] as String?,
                titulo: fb['title'] as String?,
                subtitulo: fb['subtitle'] as String?,
                descricao: fb['description'] as String?,
                imagemUrl: fb['icon'] as String?,
              ),
              fullscreenDialog: true,
            ),
          )
              .then((_) {
            // Recarrega feedbacks quando voltar da página de detalhes
            _loadFeedbacks();
          });
        }
      };
      return fb;
    }).toList();

    // Desafios carregados da API
    final desafios = _desafios.map((desafio) {
      // Adiciona onTap para navegar para a página de detalhes do desafio
      desafio['onTap'] = () {
        _navigateToDesafio(
          desafio['id'].toString(),
          desafio['title'] as String?,
          desafio['subtitle'] as String?,
          desafio['value'] as String?,
          desafio['valueIcon'] as String?,
          imagemUrl: desafio['icon'] as String?,
          descricao: desafio['description'] as String?,
          instrucoes: desafio['instrucoes'] as String?,
          tipoQuantidadePessoas: desafio['tipo_quantidade_pessoas'] as String?,
          isGrupo: desafio['is_grupo'] as bool?,
          dataExpiracao: desafio['data_expiracao'] as String?,
        );
      };
      return desafio;
    }).toList();

    // Quizzes carregados da API
    final quizzes = _quizzes.map((quiz) {
      // Adiciona onTap para navegar para a página de detalhes do quiz
      quiz['onTap'] = () {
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
      };
      return quiz;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () async {
            debugPrint('🔄 Pull-to-refresh acionado em Interações!');
            // Atualiza dados do usuário (pontos e progresso)
            final authService = AuthService(http.Client());
            await authService.refreshUserData();
            if (mounted) {
              setState(() {});
            }
            await _loadAllData();
          },
          child: Column(
            children: [
              // Barra superior com perfil, logo e notificações (sempre visível)
              Container(
                padding: const EdgeInsets.only(top: 30),
                color: const Color(0xFFF4F4F4),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Avatar sempre visível
                      GestureDetector(
                        onTap: () {
                          widget.onNavigate?.call(4);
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
              // Barra de filtros quando estiver em modo "Ver todos"
              if (_viewMode != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.only(
                      top: 12, left: 20, right: 20, bottom: 20),
                  color: const Color(0xFFF4F4F4),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        // Botão de voltar à esquerda dos filtros (sem fundo, apenas ícone)
                        InkWell(
                          onTap: () {
                            setState(() {
                              _viewMode = null;
                            });
                          },
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 20,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(width: 12),
                        _buildFilterButton(
                            'Feedbacks', _viewMode == 'feedbacks'),
                        _buildFilterButton('Desafios', _viewMode == 'desafios'),
                        _buildFilterButton('Quizzes', _viewMode == 'quizzes'),
                      ],
                    ),
                  ),
                ),
              // Saudação e pontos fixos no topo (oculto quando estiver em modo "Ver todos")
              if (_viewMode == null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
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
              // Título (oculto quando estiver em modo "Ver todos")
              if (_viewMode == null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.only(
                      top: 15, left: 20, right: 20, bottom: 0),
                  color: const Color(0xFFF4F4F4),
                  child: const Text(
                    'Participe e \nacumule pontos!',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF333333),
                    ),
                  ),
                ),
              // Espaçamento apenas quando não estiver em modo "Ver todos"
              if (_viewMode == null)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
                  color: const Color(0xFFF4F4F4),
                  child: const SizedBox(
                    height: 5,
                  ),
                ),
              // Conteúdo principal - muda baseado no modo de visualização
              Expanded(
                child: _viewMode == null
                    ? _buildNormalView(minhasInteracoes, desafios, quizzes)
                    : _viewMode == 'feedbacks'
                        ? _buildAllFeedbacksView()
                        : _viewMode == 'quizzes'
                            ? _buildAllQuizzesView()
                            : _buildAllDesafiosView(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Método para renderizar a visualização normal (3 listas horizontais)
  Widget _buildNormalView(
    List<Map<String, dynamic>> minhasInteracoes,
    List<Map<String, dynamic>> desafios,
    List<Map<String, dynamic>> quizzes,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          buildSectionWithHorizontalList(
            'Feedbacks',
            minhasInteracoes,
            isLoading: _isLoadingFeedbacks,
          ),
          const SizedBox(height: 16),
          buildSectionWithHorizontalList(
            'Desafios',
            desafios,
            isLoading: _isLoadingDesafios,
          ),
          const SizedBox(height: 16),
          buildSectionWithHorizontalList(
            'Quizzes',
            quizzes,
            isLoading: _isLoadingQuizzes,
          ),
          const SizedBox(height: 48),
        ],
      ),
    );
  }

  // Método para renderizar a visualização completa de feedbacks
  Widget _buildAllFeedbacksView() {
    if (_isLoadingFeedbacks) {
      return const GridSkeletonList(itemCount: 6);
    }

    if (_feedbacks.isEmpty) {
      return const Center(
        child: Text(
          'Nenhum feedback disponível',
          style: TextStyle(
            fontSize: 16,
            color: Color(0xFF999999),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadFeedbacks,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.75,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
          ),
          itemCount: _feedbacks.length,
          itemBuilder: (context, index) {
            final feedback = _feedbacks[index];
            return _buildFeedbackGridCard(feedback);
          },
        ),
      ),
    );
  }

  // Método para renderizar a visualização completa de quizzes
  Widget _buildAllQuizzesView() {
    if (_isLoadingQuizzes) {
      return const GridSkeletonList(itemCount: 6);
    }

    if (_quizzes.isEmpty) {
      return const Center(
        child: Text(
          'Nenhum quiz disponível',
          style: TextStyle(
            fontSize: 16,
            color: Color(0xFF999999),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadQuizzes,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.75,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
          ),
          itemCount: _quizzes.length,
          itemBuilder: (context, index) {
            final quiz = _quizzes[index];
            return _buildQuizGridCard(quiz);
          },
        ),
      ),
    );
  }

  // Método para renderizar a visualização completa de desafios
  Widget _buildAllDesafiosView() {
    if (_isLoadingDesafios) {
      return const GridSkeletonList(itemCount: 6);
    }

    if (_desafios.isEmpty) {
      return const Center(
        child: Text(
          'Nenhum desafio disponível',
          style: TextStyle(
            fontSize: 16,
            color: Color(0xFF999999),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDesafios,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.75,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
          ),
          itemCount: _desafios.length,
          itemBuilder: (context, index) {
            final desafio = _desafios[index];
            return _buildDesafioGridCard(desafio);
          },
        ),
      ),
    );
  }

  // Card de feedback para o grid
  Widget _buildFeedbackGridCard(Map<String, dynamic> feedback) {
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
            _loadFeedbacks();
          });
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF4F4F4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          children: [
            // Imagem de fundo
            if (hasImage)
              Positioned.fill(
                child: ClipRRect(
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
              ),
            // Gradiente escuro na parte inferior (só se imagem carregou)
            if (hasImage)
              Positioned.fill(
                child: Container(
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
              ),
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Card de quiz para o grid
  Widget _buildQuizGridCard(Map<String, dynamic> quiz) {
    final imageUrl = quiz['icon'] as String?;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    
    return GestureDetector(
      onTap: () {
        _navigateToQuiz(
          quiz['id'].toString(),
          quiz['title'] as String?,
          quiz['subtitle'] as String?,
          quiz['value'] as String?,
          quiz['valueIcon'] as String?,
          imagemUrl: imageUrl,
          descricao: quiz['description'] as String?,
          instrucoes: quiz['instrucoes'] as String?,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF4F4F4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          children: [
            // Imagem de fundo
            if (hasImage)
              Positioned.fill(
                child: ClipRRect(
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
              ),
            // Gradiente escuro na parte inferior (só se imagem carregou)
            if (hasImage)
              Positioned.fill(
                child: Container(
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
              ),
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
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  Text(
                    quiz['title'] as String? ?? 'Quiz',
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Card de desafio para o grid
  Widget _buildDesafioGridCard(Map<String, dynamic> desafio) {
    final imageUrl = desafio['icon'] as String?;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    
    return GestureDetector(
      onTap: () {
        _navigateToDesafio(
          desafio['id'].toString(),
          desafio['title'] as String?,
          desafio['subtitle'] as String?,
          desafio['value'] as String?,
          desafio['valueIcon'] as String?,
          imagemUrl: imageUrl,
          descricao: desafio['description'] as String?,
          tipoQuantidadePessoas: desafio['tipo_quantidade_pessoas'] as String?,
          isGrupo: desafio['is_grupo'] as bool?,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF4F4F4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          children: [
            // Imagem de fundo
            if (hasImage)
              Positioned.fill(
                child: ClipRRect(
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
              ),
            // Gradiente escuro na parte inferior (só se imagem carregou)
            if (hasImage)
              Positioned.fill(
                child: Container(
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
              ),
            if (desafio['badge'] != null)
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
                    desafio['badge'] as String,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              ),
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
                      desafio['valueIcon'] as String? ??
                          'assets/images/estela.png',
                      width: 16,
                      height: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      desafio['value'] as String? ?? '+0',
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
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  Text(
                    desafio['title'] as String? ?? 'Desafio',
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Método para construir botão de filtro
  Widget _buildFilterButton(String text, bool isSelected) {
    return Container(
      margin: const EdgeInsets.only(right: 10),
      child: TextButton(
        onPressed: () {
          setState(() {
            if (text == 'Feedbacks') {
              _viewMode = 'feedbacks';
            } else if (text == 'Desafios') {
              _viewMode = 'desafios';
            } else if (text == 'Quizzes') {
              _viewMode = 'quizzes';
            }
          });
        },
        style: TextButton.styleFrom(
          backgroundColor: isSelected ? const Color(0xFFFFDD01) : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: isSelected ? Colors.transparent : Colors.grey[300]!,
            ),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isSelected ? Colors.black : Colors.black,
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _InteractionHorizontalCard extends StatelessWidget {
  final String iconPath;
  final String title;
  final String subtitle;
  final String value;
  final String valueIcon;
  final String? badge;
  final VoidCallback? onTap;

  const _InteractionHorizontalCard({
    required this.iconPath,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.valueIcon,
    this.badge,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const double cardWidth = 200;
    const double cardHeight = 160; // aumentado para evitar overflow
    final hasImage = iconPath.isNotEmpty && iconPath != 'assets/images/menu_interacoes.png';
    
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: cardWidth,
        height: cardHeight,
        margin: const EdgeInsets.only(right: 14),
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
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: iconPath.startsWith('http')
                      ? Image.network(
                          iconPath,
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
                          iconPath,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return const SizedBox.shrink();
                          },
                        ),
                ),
              ),
            // Gradiente escuro na parte inferior (só se imagem carregou)
            if (hasImage)
              Positioned.fill(
                child: Container(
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
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Badge NOVO canto superior esquerdo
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
              const SizedBox(height: 4), // espaçamento extra para evitar corte
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
