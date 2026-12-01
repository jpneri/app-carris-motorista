import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/user_greeting.dart';
import '../widgets/skeleton_loader.dart';
import '../api/formacao_service.dart';
import '../api/auth_service.dart';
import '../services/global_refresh_service.dart';
import 'course_detail_page.dart';

// ValueNotifier para notificar quando a página de cursos deve recarregar
final ValueNotifier<bool> cursosPageRefreshNotifier =
    ValueNotifier<bool>(false);

class CursosPagina extends StatefulWidget {
  final Function(int)? onNavigate;
  const CursosPagina({super.key, this.onNavigate});

  @override
  State<CursosPagina> createState() => _CursosPaginaState();

  /// Método estático para forçar refresh da página de cursos
  static void refresh() {
    cursosPageRefreshNotifier.value = !cursosPageRefreshNotifier.value;
  }
}

class _CursosPaginaState extends State<CursosPagina> {
  String _selectedFilter = 'Todos';
  final ScrollController _filtersScrollController = ScrollController();

  List<Map<String, dynamic>> _cursos = [];
  List<Map<String, dynamic>> _categorias = [];
  bool _isLoadingCategorias = true;
  bool _isLoadingCursos = true;
  String? _errorMessage;
  DateTime? _lastLoadTime;
  bool _isFirstLoad = true;

  @override
  void initState() {
    super.initState();
    // Escuta notificações de refresh
    cursosPageRefreshNotifier.addListener(_onRefreshNotified);
    _loadAllData();
  }

  @override
  void dispose() {
    cursosPageRefreshNotifier.removeListener(_onRefreshNotified);
    _filtersScrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Força recarregamento toda vez que a página é aberta/torna-se visível
    if (_isFirstLoad) {
      _isFirstLoad = false;
      return; // Primeira chamada já foi feita no initState
    }

    final now = DateTime.now();
    if (_lastLoadTime == null ||
        now.difference(_lastLoadTime!).inSeconds >= 1) {
      debugPrint('🔄 Página Cursos aberta - forçando recarregamento...');
      _loadAllData();
    }
  }

  void _onRefreshNotified() {
    debugPrint('🔄 Cursos: Notificação de refresh recebida');
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    _lastLoadTime = DateTime.now();

    // Atualiza pontos e notificações
    await _updatePointsAndNotifications();

    await Future.wait([
      _loadCategorias(),
      _loadFormacoes(),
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

  Future<void> _loadCategorias() async {
    setState(() {
      _isLoadingCategorias = true;
    });

    try {
      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      final categorias = await formacaoService.getCategorias();

      setState(() {
        _categorias = categorias;
        _isLoadingCategorias = false;
      });

      debugPrint('✅ ${categorias.length} categorias carregadas');
    } catch (e) {
      debugPrint('❌ Erro ao carregar categorias: $e');
      setState(() {
        _isLoadingCategorias = false;
        _errorMessage = 'Erro ao carregar categorias';
      });
    }
  }

  Future<void> _loadFormacoes() async {
    setState(() {
      _isLoadingCursos = true;
    });

    try {
      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      final formacoes = await formacaoService.getFormacoesDisponiveis();

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📋 DADOS BRUTOS DA API (ANTES DA CONVERSÃO)');
      debugPrint('═══════════════════════════════════════════');
      for (var formacao in formacoes) {
        debugPrint('Formação ID: ${formacao['id']}');
        debugPrint('  Nome: ${formacao['nome']}');
        debugPrint('  recompensa_moeda: ${formacao['recompensa_moeda']}');
        debugPrint('  valor_a_ganhar: ${formacao['valor_a_ganhar']}');
        debugPrint('  recompensa_valor: ${formacao['recompensa_valor']}');
        debugPrint('');
      }
      debugPrint('═══════════════════════════════════════════');

      setState(() {
        _cursos = formacoes
            .map((f) => FormacaoService.convertFormacaoToCardFormat(f))
            .toList();
        _isLoadingCursos = false;
      });

      debugPrint('✅ ${_cursos.length} formações carregadas');

      // Debug: mostra dados após conversão
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📋 DADOS APÓS CONVERSÃO');
      debugPrint('═══════════════════════════════════════════');
      for (var curso in _cursos) {
        debugPrint('Curso ID: ${curso['id']}');
        debugPrint('  Título: ${curso['title']}');
        debugPrint('  Image: ${curso['image']}');
        debugPrint('  Moeda: ${curso['moeda']}');
        debugPrint('  Points: ${curso['points']}');
        debugPrint('  ValueIcon: ${curso['valueIcon']}');
        debugPrint('');
      }
      debugPrint('═══════════════════════════════════════════');
    } catch (e) {
      debugPrint('❌ Erro ao carregar formações: $e');
      setState(() {
        _isLoadingCursos = false;
        _errorMessage = 'Erro ao carregar formações';
      });
    }
  }

  List<String> get filtros {
    final categoriasNomes =
        _categorias.map((c) => c['nome'] as String).toList();
    return ['Todos', ...categoriasNomes];
  }

  // Função para ativar o filtro quando clicar em "Ver todos"
  void _activateFilter(String category) {
    setState(() {
      _selectedFilter = category;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_filtersScrollController.hasClients) {
        _filtersScrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  // Função para navegar para a página de detalhes do curso
  void _navigateToCourseDetail(Map<String, dynamic> curso) {
    final formacaoId = int.tryParse(curso['id'] ?? '');
    if (formacaoId == null) {
      debugPrint('❌ ID de formação inválido: ${curso['id']}');
      return;
    }

    Navigator.of(context)
        .push(
      MaterialPageRoute(
        builder: (context) => CourseDetailPage(
          formacaoId: formacaoId,
          formacaoData: curso,
          onNavigate: widget.onNavigate,
        ),
        fullscreenDialog: true,
      ),
    )
        .then((_) {
      // Recarrega formações após voltar (pode ter se inscrito)
      _loadFormacoes();
    });
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF4F4F4),
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    final cursosFiltrados = _selectedFilter == 'Todos'
        ? _cursos
        : _cursos.where((c) => c['category'] == _selectedFilter).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Barra superior com perfil, logo e notificações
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
            // Container com nome e pontos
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
            // Título da página
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.only(top: 5, left: 20, right: 20, bottom: 8),
              color: const Color(0xFFF4F4F4),
              child: const Text(
                'O que quer aprender hoje?',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
            ),
            // Filtros (sempre com rolagem horizontal, como na loja)
            Container(
              width: double.infinity,
              color: const Color(0xFFF4F4F4),
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: _isLoadingCategorias
                  ? const HorizontalFilterSkeletonList(itemCount: 5)
                      : SingleChildScrollView(
                          controller: _filtersScrollController,
                          scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.center,
                            children: filtros
                                .map((f) =>
                                    _buildFilterButton(f, _selectedFilter == f))
                                .toList(),
                          ),
                        ),
            ),
            const SizedBox(height: 8),
            // Conteúdo principal
            Expanded(
              child: _isLoadingCursos
                  ? const GridSkeletonList(itemCount: 6)
                  : _errorMessage != null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _errorMessage!,
                                style: const TextStyle(color: Colors.red),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: _loadAllData,
                                child: const Text('Tentar novamente'),
                              ),
                            ],
                          ),
                        )
                      : _cursos.isEmpty
                          ? const Center(
                              child: Text(
                                'Nenhuma formação disponível',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Color(0xFF999999),
                                ),
                              ),
                            )
                          : _selectedFilter == 'Todos'
                              ? RefreshIndicator(
                                  onRefresh: () async {
                                    debugPrint(
                                        '🔄 Pull-to-refresh acionado em Cursos!');
                                    // Define estados de loading para mostrar skeletons ANTES de carregar
                                    if (mounted) {
                                      setState(() {
                                        _isLoadingCursos = true;
                                        _isLoadingCategorias = true;
                                      });
                                    }
                                    // Aguarda um frame para garantir que o setState foi aplicado
                                    await Future.microtask(() {});
                                    // Atualiza dados do usuário (pontos e progresso)
                                    final authService =
                                        AuthService(http.Client());
                                    await authService.refreshUserData();
                                    if (mounted) {
                                      setState(() {});
                                    }
                                    await _loadAllData();
                                  },
                                  child: ListView(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 0),
                                    children: [
                                      // Agrupa por categoria
                                      ...filtros
                                          .where((f) => f != 'Todos')
                                          .map((categoria) {
                                        final cursosCategoria = _cursos
                                            .where((c) =>
                                                c['category'] == categoria)
                                            .toList();
                                        if (cursosCategoria.isEmpty) {
                                          return const SizedBox.shrink();
                                        }
                                        return _buildSection(
                                            categoria, cursosCategoria);
                                      }),
                                    ],
                                  ),
                                )
                              : cursosFiltrados.isEmpty
                                  ? const Center(
                                      child: Text(
                                        'Nenhum curso encontrado',
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: Color(0xFF999999),
                                        ),
                                      ),
                                    )
                                  : RefreshIndicator(
                                      onRefresh: () async {
                                        debugPrint(
                                            '🔄 Pull-to-refresh acionado em Cursos!');
                                        // Define estados de loading para mostrar skeletons ANTES de carregar
                                        if (mounted) {
                                          setState(() {
                                            _isLoadingCursos = true;
                                            _isLoadingCategorias = true;
                                          });
                                        }
                                        // Aguarda um frame para garantir que o setState foi aplicado
                                        await Future.microtask(() {});
                                        // Atualiza dados do usuário (pontos e progresso)
                                        final authService =
                                            AuthService(http.Client());
                                        await authService.refreshUserData();
                                        if (mounted) {
                                          setState(() {});
                                        }
                                        await _loadAllData();
                                      },
                                      child: GridView.builder(
                                        padding: const EdgeInsets.all(16),
                                        gridDelegate:
                                            const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 2,
                                          childAspectRatio: 0.68,
                                          crossAxisSpacing: 16,
                                          mainAxisSpacing: 16,
                                        ),
                                        itemCount: cursosFiltrados.length,
                                        itemBuilder: (context, index) {
                                          final curso = cursosFiltrados[index];
                                          return GestureDetector(
                                            onTap: () {
                                              _navigateToCourseDetail(curso);
                                            },
                                            child: _buildGridCourseCard(curso),
                                          );
                                        },
                                      ),
                                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterButton(String text, bool isSelected) {
    return Container(
      margin: const EdgeInsets.only(right: 10),
      child: TextButton(
      onPressed: () => setState(() => _selectedFilter = text),
      style: TextButton.styleFrom(
        backgroundColor: isSelected ? const Color(0xFFFFDD01) : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        minimumSize: const Size(0, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          side: isSelected
              ? BorderSide.none
                : BorderSide(
                    color: Colors.grey[300]!,
                  ),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: isSelected ? Colors.black : Colors.grey[600],
            fontSize: 14,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildSection(String section, List<Map<String, dynamic>> cursos) {
    if (cursos.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 18, bottom: 8, right: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                section,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 130,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...cursos.map((curso) => Padding(
                      padding: const EdgeInsets.only(left: 14, right: 0),
                      child: SizedBox(
                        width: 210,
                        child: GestureDetector(
                          onTap: () {
                            _navigateToCourseDetail(curso);
                          },
                          child: _buildCourseCard(curso),
                        ),
                      ),
                    )),
                Padding(
                  padding: const EdgeInsets.only(left: 12, right: 16),
                  child: GestureDetector(
                    onTap: () => _activateFilter(section),
                    child: SizedBox(
                      width: 80,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: const [
                          Text(
                            'Ver todos',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF222222),
                            ),
                          ),
                          SizedBox(height: 8),
                          Icon(Icons.arrow_forward,
                              color: Color(0xFF222222), size: 22),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCourseCard(Map<String, dynamic> curso) {
    final imageUrl = curso['image'] as String?;

    return _CourseCardWithImage(
      imageUrl: imageUrl,
      curso: curso,
      borderRadius: 18.0,
    );
  }

  Widget _buildGridCourseCard(Map<String, dynamic> curso) {
    final imageUrl = curso['image'] as String?;

    return _CourseCardWithImage(
      imageUrl: imageUrl,
      curso: curso,
      borderRadius: 8.0,
    );
  }
}

class _CourseCardWithImage extends StatefulWidget {
  final String? imageUrl;
  final Map<String, dynamic> curso;
  final double borderRadius;

  const _CourseCardWithImage({
    required this.imageUrl,
    required this.curso,
    required this.borderRadius,
  });

  @override
  State<_CourseCardWithImage> createState() => _CourseCardWithImageState();
}

class _CourseCardWithImageState extends State<_CourseCardWithImage> {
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
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        color: const Color(0xFFF4F4F4),
      ),
      child: Stack(
        children: [
          // Imagem de fundo
          if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              child: Image.network(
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
              ),
            ),
          // Gradiente escuro na parte inferior (só se imagem carregou)
          if (hasValidImage)
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.borderRadius),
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
          // Conteúdo
          Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // Pontos no topo direito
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
                          widget.curso['valueIcon'] as String? ??
                            'assets/images/estela.png',
                        width: 16,
                        height: 16,
                      ),
                        const SizedBox(width: 6),
                      Text(
                          '+${widget.curso['points']}',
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
                  // Título
                  Text(
                  widget.curso['title'] as String? ?? '',
                  style: TextStyle(
                    fontSize: 15,
                      fontWeight: FontWeight.w600,
                    color:
                        hasValidImage ? Colors.white : const Color(0xFF333333),
                      fontFamily: 'Inter',
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 6),
                  // Duração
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
                      const Icon(Icons.access_time,
                          size: 14, color: Color(0xFF3D8FEF)),
                        const SizedBox(width: 4),
                        Text(
                        widget.curso['duration'] as String? ?? '',
                          style: const TextStyle(
                          fontSize: 12,
                            color: Color(0xFF3D8FEF),
                            fontWeight: FontWeight.w500,
                            fontFamily: 'Inter',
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
