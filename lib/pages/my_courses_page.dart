import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/user_greeting.dart';
import '../widgets/skeleton_loader.dart';
import '../api/api_constants.dart';
import '../api/formacao_service.dart';
import '../api/auth_service.dart';
import '../courses/formacao_quiz_page.dart';
// Certifique-se de adicionar ao seu pubspec.yaml:
// video_player: ^2.7.0
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';

// ValueNotifier para notificar quando a página de meus cursos deve recarregar
final ValueNotifier<bool> meusCursosPageRefreshNotifier =
    ValueNotifier<bool>(false);

// ValueNotifier para abrir um curso específico automaticamente
final ValueNotifier<Map<String, dynamic>?> meusCursosOpenCourseNotifier =
    ValueNotifier<Map<String, dynamic>?>(null);

class MyCoursesPage extends StatefulWidget {
  final Function(int)? onNavigate;
  const MyCoursesPage({super.key, this.onNavigate});

  @override
  State<MyCoursesPage> createState() => _MyCoursesPageState();

  /// Método estático para forçar refresh da página de meus cursos
  static void refresh() {
    meusCursosPageRefreshNotifier.value = !meusCursosPageRefreshNotifier.value;
  }

  /// Método estático para abrir um curso específico automaticamente
  static void openCourse(int formacaoId, String title) {
    meusCursosOpenCourseNotifier.value = {
      'formacaoId': formacaoId,
      'title': title,
    };
  }
}

class _MyCoursesPageState extends State<MyCoursesPage> {
  bool _showCourseDetail = false;
  Map<String, dynamic>? _courseDetailData;
  int? _selectedFormacaoId;

  List<Map<String, dynamic>> _cursos = [];
  List<Map<String, dynamic>> _cursosFiltrados = [];
  bool _isLoading = true;
  String? _errorMessage;
  DateTime? _lastLoadTime;
  bool _isFirstLoad = true;

  // Filtros selecionados
  String _selectedArea = 'todas';
  String _selectedStatus = 'todos';

  @override
  void initState() {
    super.initState();
    // Inicializa a lista filtrada vazia
    _cursosFiltrados = [];
    // Escuta notificações de refresh
    meusCursosPageRefreshNotifier.addListener(_onRefreshNotified);
    // Escuta notificações para abrir curso automaticamente
    meusCursosOpenCourseNotifier.addListener(_onOpenCourseNotified);
    _loadMeusCursos();

    // Verifica se há um curso para abrir imediatamente
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndOpenCourse();
    });
  }

  @override
  void dispose() {
    meusCursosPageRefreshNotifier.removeListener(_onRefreshNotified);
    meusCursosOpenCourseNotifier.removeListener(_onOpenCourseNotified);
    super.dispose();
  }

  void _checkAndOpenCourse() {
    final courseData = meusCursosOpenCourseNotifier.value;
    if (courseData != null) {
      final formacaoId = courseData['formacaoId'] as int?;
      final title = courseData['title'] as String? ?? '';

      if (formacaoId != null) {
        setState(() {
          _showCourseDetail = true;
          _selectedFormacaoId = formacaoId;
          _courseDetailData = {'title': title};
        });
        // Limpa o notifier após usar
        meusCursosOpenCourseNotifier.value = null;
      }
    }
  }

  void _onOpenCourseNotified() {
    _checkAndOpenCourse();
  }

  /// Aplica os filtros selecionados na listagem de cursos
  void _applyFilters() {
    // Se ambos os filtros estão em "todos"/"todas", mostra todos os cursos
    if (_selectedArea == 'todas' && _selectedStatus == 'todos') {
      _cursosFiltrados = List.from(_cursos);
      return;
    }

    _cursosFiltrados = _cursos.where((curso) {
      // Filtro por área (categoria) - comparação direta com categoria_nome
      bool matchesArea = true;
      if (_selectedArea != 'todas') {
        final categoriaNome = curso['categoria_nome'] as String? ?? '';
        // Comparação case-insensitive direta
        matchesArea = categoriaNome.toLowerCase() == _selectedArea.toLowerCase();
      }

      // Filtro por status
      bool matchesStatus = true;
      if (_selectedStatus != 'todos') {
        final status = (curso['subtitle'] as String? ?? '').toLowerCase();
        final statusNormalizado = _normalizeStatus(status);
        final statusFiltro = _normalizeStatus(_selectedStatus);
        matchesStatus = statusNormalizado == statusFiltro;
      }

      return matchesArea && matchesStatus;
    }).toList();

    debugPrint(
        '🔍 Filtros aplicados - Área: $_selectedArea, Status: $_selectedStatus');
    debugPrint(
        '📊 Resultado: ${_cursosFiltrados.length} de ${_cursos.length} cursos');
  }

  /// Normaliza o status para comparação
  String _normalizeStatus(String status) {
    switch (status.toLowerCase()) {
      case 'cursando':
        return 'cursando';
      case 'avaliação':
      case 'avaliacao':
        return 'avaliação';
      case 'concluído':
      case 'concluido':
        return 'concluído';
      default:
        return status.toLowerCase();
    }
  }

  /// Extrai as categorias únicas dos cursos carregados
  /// Retorna diretamente os nomes das categorias (categoria_nome) sem mapeamento
  List<String> _getAreasDisponiveis() {
    final Set<String> categoriasEncontradas = {'todas'}; // Sempre inclui "todas"

    for (var curso in _cursos) {
      final categoriaNome = curso['categoria_nome'] as String?;
      if (categoriaNome != null && categoriaNome.isNotEmpty) {
        categoriasEncontradas.add(categoriaNome);
      }
    }

    // Retorna a lista ordenada (com "todas" sempre primeiro)
    final lista = categoriasEncontradas.toList();
    lista.sort((a, b) {
      if (a == 'todas') return -1;
      if (b == 'todas') return 1;
      return a.compareTo(b);
    });
    return lista;
  }

  /// Extrai os status únicos dos cursos carregados
  /// Sempre inclui "todos" como primeira opção
  List<String> _getStatusDisponiveis() {
    final Set<String> statusEncontrados = {'todos'}; // Sempre inclui "todos"

    for (var curso in _cursos) {
      final status = (curso['subtitle'] as String? ?? '').toLowerCase();
      final statusNormalizado = _normalizeStatus(status);
      
      // Adiciona o status normalizado à lista
      if (statusNormalizado.isNotEmpty && statusNormalizado != 'todos') {
        // Converte de volta para o formato de exibição
        String statusExibicao;
        switch (statusNormalizado) {
          case 'cursando':
            statusExibicao = 'cursando';
            break;
          case 'avaliação':
            statusExibicao = 'avaliação';
            break;
          case 'concluído':
            statusExibicao = 'concluído';
            break;
          default:
            statusExibicao = statusNormalizado;
        }
        statusEncontrados.add(statusExibicao);
      }
    }

    // Retorna a lista ordenada (com "todos" sempre primeiro)
    final lista = statusEncontrados.toList();
    lista.sort((a, b) {
      if (a == 'todos') return -1;
      if (b == 'todos') return 1;
      // Ordem específica: cursando, avaliação, concluído
      final ordem = {'cursando': 1, 'avaliação': 2, 'concluído': 3};
      final ordemA = ordem[a] ?? 99;
      final ordemB = ordem[b] ?? 99;
      if (ordemA != ordemB) return ordemA.compareTo(ordemB);
      return a.compareTo(b);
    });
    return lista;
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
      _loadMeusCursos();
    }
  }

  void _onRefreshNotified() {
    _loadMeusCursos();
  }

  Future<void> _loadMeusCursos() async {
    _lastLoadTime = DateTime.now();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      final cursosApi = await formacaoService.getMeusCursos();

      setState(() {
        _cursos = cursosApi.map((curso) => _mapCursoFromApi(curso)).toList();
        
        // Verifica se a área selecionada ainda está disponível
        final areasDisponiveis = _getAreasDisponiveis();
        if (!areasDisponiveis.contains(_selectedArea)) {
          _selectedArea = 'todas';
        }
        
        // Verifica se o status selecionado ainda está disponível
        final statusDisponiveis = _getStatusDisponiveis();
        if (!statusDisponiveis.contains(_selectedStatus)) {
          _selectedStatus = 'todos';
        }
        
        _applyFilters(); // Aplica os filtros após carregar
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Erro ao carregar cursos';
      });
    }
  }

  /// Mapeia os dados da API para o formato usado na interface
  Map<String, dynamic> _mapCursoFromApi(Map<String, dynamic> cursoApi) {
    // Função auxiliar para converter valores de forma segura para String
    String? safeString(dynamic value) {
      if (value == null) return null;
      if (value is String) return value;
      return value.toString();
    }

    // Função auxiliar para converter valores de forma segura para int
    int safeInt(dynamic value, [int defaultValue = 0]) {
      if (value == null) return defaultValue;
      if (value is int) return value;
      if (value is String) {
        return int.tryParse(value) ?? defaultValue;
      }
      return defaultValue;
    }

    // Mapeia o status
    String subtitle;
    switch (cursoApi['status']?.toString().toLowerCase()) {
      case 'cursando':
        subtitle = 'Cursando';
        break;
      case 'avaliacao':
        subtitle = 'Avaliação';
        break;
      case 'concluido':
        subtitle = 'Concluído';
        break;
      default:
        subtitle = cursoApi['status']?.toString() ?? 'Cursando';
    }

    // Formata o progresso
    int progressoAtual = safeInt(cursoApi['progresso_atual']);
    int progressoTotal = safeInt(cursoApi['progresso_total']);

    // Correção: Se progresso_atual for maior que progresso_total,
    // isso indica um erro na API. Ajustamos para que progresso_total
    // seja pelo menos igual a progresso_atual
    if (progressoAtual > progressoTotal && progressoAtual > 0) {
      debugPrint(
          '⚠️ Erro na API: progresso_atual ($progressoAtual) > progresso_total ($progressoTotal) para curso ${cursoApi['id']}');
      debugPrint('   Ajustando progresso_total para $progressoAtual');
      progressoTotal = progressoAtual;
    }

    final progress = '$progressoAtual/$progressoTotal';

    // Determina se está concluído
    final isDone = cursoApi['status']?.toString().toLowerCase() == 'concluido';

    // Formata a data de inscrição
    String? inscricaoDataFormatada;
    final inscricaoData = safeString(cursoApi['inscricao_data']);
    if (inscricaoData != null) {
      try {
        final date = DateTime.parse(inscricaoData);
        inscricaoDataFormatada = '${date.day}/${date.month}/${date.year}';
      } catch (e) {
        inscricaoDataFormatada = inscricaoData;
      }
    }

    // A API já retorna imagem_url com URL completa ou null
    final imageUrl = safeString(cursoApi['imagem_url']);
    if (imageUrl != null && imageUrl.isNotEmpty) {
      debugPrint(
          '🖼️ Imagem encontrada para curso ${cursoApi['id']}: $imageUrl');
    } else {
      debugPrint('⚠️ Nenhuma imagem encontrada para curso ${cursoApi['id']}');
    }

    return {
      'id': cursoApi['id'],
      'nome': safeString(cursoApi['nome']) ?? '',
      'categoria_nome': safeString(cursoApi['categoria_nome']),
      'duracao': safeString(cursoApi['duracao']),
      'inscricao_id': cursoApi['inscricao_id'],
      'status': cursoApi['status'],
      'progresso_atual': progressoAtual,
      'progresso_total': progressoTotal,
      'aproveitamento': cursoApi['aproveitamento'],
      'inscricao_data': inscricaoDataFormatada,
      // Campos para a interface
      'title': safeString(cursoApi['nome']) ?? '',
      'subtitle': subtitle,
      'progress': progress,
      'showProgress': !isDone,
      'isDone': isDone,
      'image': imageUrl, // Adiciona o campo image mapeado
      // Dados originais da API para uso posterior
      'curso_original': cursoApi,
    };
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
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
              color: const Color(0xFFF4F4F4),
              child: const SizedBox(
                height: 5,
              ),
            ),
            // Conteúdo principal
            Expanded(
              child: _showCourseDetail && _selectedFormacaoId != null
                  ? CourseDetailPage(
                      formacaoId: _selectedFormacaoId!,
                      title: _courseDetailData?['title'] ?? '',
                      onBack: () => setState(() {
                        _showCourseDetail = false;
                        _selectedFormacaoId = null;
                      }),
                      onNavigate: widget.onNavigate,
                    )
                  : RefreshIndicator(
                      onRefresh: _loadMeusCursos,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.arrow_back_ios_new,
                                      color: Colors.black, size: 22),
                                  onPressed: () {
                                    widget.onNavigate?.call(4);
                                  },
                                ),
                                const SizedBox(width: 4),
                                const Text(
                                  'Meus Cursos',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF333333),
                                  ),
                                ),
                                Spacer(),
                                GestureDetector(
                                  onTap: () async {
                                    final areasDisponiveis = _getAreasDisponiveis();
                                    final statusDisponiveis = _getStatusDisponiveis();
                                    final result = await Navigator.of(context)
                                        .push<Map<String, String>>(
                                      MaterialPageRoute(
                                        fullscreenDialog: true,
                                        builder: (context) => FilterPage(
                                          initialArea: _selectedArea,
                                          initialStatus: _selectedStatus,
                                          availableAreas: areasDisponiveis,
                                          availableStatus: statusDisponiveis,
                                        ),
                                      ),
                                    );

                                    if (result != null) {
                                      setState(() {
                                        _selectedArea =
                                            result['area'] ?? 'todas';
                                        _selectedStatus =
                                            result['status'] ?? 'todos';
                                        _applyFilters();
                                      });
                                    }
                                  },
                                  child: Image.asset(
                                    'assets/images/filtro.png',
                                    width: 26,
                                    height: 26,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _isLoading
                                ? const VerticalListSkeleton(
                                    itemCount: 5,
                                    itemHeight: 80,
                                    shrinkWrap: true)
                                : _errorMessage != null
                                    ? Center(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Padding(
                                              padding:
                                                  const EdgeInsets.all(32.0),
                                              child: Text(
                                                _errorMessage!,
                                                style: const TextStyle(
                                                    color: Colors.red),
                                              ),
                                            ),
                                            ElevatedButton(
                                              onPressed: _loadMeusCursos,
                                              child: const Text(
                                                  'Tentar novamente'),
                                            ),
                                          ],
                                        ),
                                      )
                                    : _cursosFiltrados.isEmpty
                                        ? const Center(
                                            child: Padding(
                                              padding: EdgeInsets.all(32.0),
                                              child: Text(
                                                'Nenhum curso encontrado',
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  color: Color(0xFF999999),
                                                ),
                                              ),
                                            ),
                                          )
                                        : Container(
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withOpacity(0.04),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: Column(
                                              children: [
                                                ...List.generate(
                                                  _cursosFiltrados.length,
                                                  (index) {
                                                    final curso =
                                                        _cursosFiltrados[index];
                                                    return _buildCourseItem(
                                                      title: curso['title']
                                                          as String,
                                                      subtitle:
                                                          curso['subtitle']
                                                              as String,
                                                      progress:
                                                          curso['progress']
                                                              as String,
                                                      showProgress:
                                                          curso['showProgress']
                                                              as bool,
                                                      isLast: index ==
                                                          _cursosFiltrados
                                                                  .length -
                                                              1,
                                                      isDone: curso['isDone']
                                                          as bool,
                                                      onTap: () {
                                                        final progressoAtual =
                                                            curso['progresso_atual']
                                                                as int;
                                                        final progressoTotal =
                                                            curso['progresso_total']
                                                                as int;
                                                        final inscricaoData =
                                                            curso['inscricao_data']
                                                                as String?;
                                                        final isDone =
                                                            curso['isDone']
                                                                as bool;

                                                        String
                                                            subtitleBottomSheet;
                                                        String
                                                            progressBottomSheet;

                                                        if (isDone) {
                                                          subtitleBottomSheet =
                                                              inscricaoData !=
                                                                      null
                                                                  ? 'Concluído em $inscricaoData'
                                                                  : 'Concluído';
                                                          progressBottomSheet =
                                                              '';
                                                        } else {
                                                          subtitleBottomSheet =
                                                              inscricaoData !=
                                                                      null
                                                                  ? 'Iniciado em $inscricaoData'
                                                                  : 'Em andamento';
                                                          progressBottomSheet =
                                                              '$progressoAtual/$progressoTotal - Concluiu $progressoAtual módulos de $progressoTotal.';
                                                        }

                                                        _showCourseDetailBottomSheet(
                                                          context,
                                                          title: curso['title']
                                                              as String,
                                                          subtitle:
                                                              subtitleBottomSheet,
                                                          progress:
                                                              progressBottomSheet,
                                                          description: curso[
                                                                      'categoria_nome'] !=
                                                                  null
                                                              ? 'Categoria: ${curso['categoria_nome']}'
                                                              : 'Descrição não disponível.',
                                                          isDone: isDone,
                                                          imageUrl:
                                                              curso['image']
                                                                  as String?,
                                                          onRetomar: () =>
                                                              setState(() {
                                                            _showCourseDetail =
                                                                true;
                                                            _selectedFormacaoId = curso[
                                                                    'id'] is int
                                                                ? curso['id']
                                                                    as int
                                                                : int.tryParse(curso[
                                                                            'id']
                                                                        .toString()) ??
                                                                    0;
                                                            _courseDetailData =
                                                                {
                                                              'title':
                                                                  curso['title']
                                                                      as String,
                                                              'description': curso[
                                                                          'categoria_nome'] !=
                                                                      null
                                                                  ? 'Categoria: ${curso['categoria_nome']}'
                                                                  : 'Descrição não disponível.',
                                                            };
                                                          }),
                                                        );
                                                      },
                                                    );
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _buildCourseItem({
  required String title,
  required String subtitle,
  required String progress,
  required bool showProgress,
  required bool isLast,
  required bool isDone,
  VoidCallback? onTap,
}) {
  return Column(
    children: [
      ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        title: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2.0),
          child: Text(
            subtitle,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: Colors.black54,
            ),
          ),
        ),
        trailing: isDone
            ? const Icon(Icons.check_circle, color: Color(0xFFFFD600), size: 32)
            : showProgress
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'Progresso',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: Colors.black54,
                        ),
                      ),
                      Text(
                        progress,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
                    ],
                  )
                : null,
      ),
      if (!isLast)
        const Divider(
          height: 0,
          thickness: 1,
          indent: 16,
          endIndent: 16,
          color: Color(0xFFF0F0F0),
        ),
    ],
  );
}

void _showCourseDetailBottomSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String progress,
  required String description,
  required bool isDone,
  required VoidCallback onRetomar,
  String? imageUrl,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 20),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 8, bottom: 16),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEEEEE),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Stack(
                  children: [
                    Container(
                      width: double.infinity,
                      height: 140,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F4F4),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: imageUrl != null && imageUrl.isNotEmpty
                            ? Image.network(
                                imageUrl,
                                width: double.infinity,
                                height: 140,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    width: double.infinity,
                                    height: 140,
                                    color: const Color(0xFFF4F4F4),
                                    child: const Center(
                                      child: Icon(Icons.image_not_supported,
                                          size: 48, color: Color(0xFFCCCCCC)),
                                    ),
                                  );
                                },
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                  if (loadingProgress == null) {
                                    return child;
                                  }
                                  return Container(
                                    width: double.infinity,
                                    height: 140,
                                    color: const Color(0xFFF4F4F4),
                                    child: const Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.black26,
                                      ),
                                    ),
                                  );
                                },
                                cacheWidth: 1200,
                                cacheHeight: 1200,
                                filterQuality: FilterQuality.low,
                              )
                            : const Center(
                                child: Icon(Icons.image,
                                    size: 48, color: Color(0xFFCCCCCC)),
                              ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.black,
                            shape: BoxShape.circle,
                          ),
                          padding: const EdgeInsets.all(4),
                          child: const Icon(Icons.close,
                              color: Colors.white, size: 20),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'CURSO',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 18),
                if (!isDone) ...[
                  const Text(
                    'Progresso',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    progress,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                const Text(
                  'Descrição',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await Future.delayed(const Duration(milliseconds: 200));
                      onRetomar();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      isDone ? 'Ver Certificado' : 'Retomar',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class FilterPage extends StatefulWidget {
  final String initialArea;
  final String initialStatus;
  final List<String> availableAreas;
  final List<String> availableStatus;

  const FilterPage({
    Key? key,
    this.initialArea = 'todas',
    this.initialStatus = 'todos',
    this.availableAreas = const ['todas', 'finanças', 'gestão', 'línguas'],
    this.availableStatus = const ['todos', 'cursando', 'avaliação', 'concluído'],
  }) : super(key: key);

  @override
  State<FilterPage> createState() => _FilterPageState();
}

class _FilterPageState extends State<FilterPage> {
  late String selectedArea;
  late String selectedStatus;
  late List<String> areas;
  late List<String> status;

  @override
  void initState() {
    super.initState();
    selectedArea = widget.initialArea;
    selectedStatus = widget.initialStatus;
    // Usa as áreas disponíveis passadas pelo widget
    areas = List.from(widget.availableAreas);
    // Usa os status disponíveis passados pelo widget
    status = List.from(widget.availableStatus);
  }

  bool get isDefault => selectedArea == 'todas' && selectedStatus == 'todos';

  void _selectArea(String area) {
    setState(() {
      selectedArea = area;
    });
  }

  void _selectStatus(String stat) {
    setState(() {
      selectedStatus = stat;
    });
  }

  void _closeAndReturn() {
    Navigator.of(context).pop();
  }

  void _applyAndReturn() {
    // Sempre retorna os valores, mesmo que sejam "todos"/"todas"
    Navigator.of(context).pop({
      'area': selectedArea,
      'status': selectedStatus,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  const Text(
                    'Filtrar por',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'área de conhecimento',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final area in areas) ...[
                          _FilterChip(
                            label: area,
                            selected: selectedArea == area,
                            onTap: () => _selectArea(area),
                          ),
                          if (area != areas.last) const SizedBox(width: 8),
                        ]
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'status',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final stat in status) ...[
                          _FilterChip(
                            label: stat,
                            selected: selectedStatus == stat,
                            onTap: () => _selectStatus(stat),
                          ),
                          if (stat != status.last) const SizedBox(width: 8),
                        ]
                      ],
                    ),
                  ),
                  const SizedBox(height: 36),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _closeAndReturn,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                                color: Colors.black, width: 1.2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: const Text(
                            'cancelar',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed:
                              _applyAndReturn, // Sempre habilitado para permitir resetar filtros
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDefault
                                ? const Color(0xFFD9D9D9)
                                : Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: Text(
                            isDefault ? 'mostrar todos' : 'filtrar',
                            style: TextStyle(
                              color: isDefault ? Colors.black : Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: GestureDetector(
                onTap: _closeAndReturn,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(6),
                  child: const Icon(Icons.close, color: Colors.white, size: 22),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  const _FilterChip({required this.label, this.selected = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFE100) : Colors.white,
          border: Border.all(
            color: selected ? const Color(0xFFFFE100) : const Color(0xFFDDDDDD),
            width: 1.2,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.black : Colors.black87,
            fontWeight: FontWeight.w500,
            fontSize: 15,
            fontFamily: 'Inter',
          ),
        ),
      ),
    );
  }
}

// NOVA PÁGINA DE DETALHES DO CURSO - INTEGRADA COM API
class CourseDetailPage extends StatefulWidget {
  final int formacaoId;
  final String title;
  final VoidCallback? onBack;
  final Function(int)? onNavigate;

  const CourseDetailPage({
    super.key,
    required this.formacaoId,
    required this.title,
    this.onBack,
    this.onNavigate,
  });

  @override
  State<CourseDetailPage> createState() => _CourseDetailPageState();
}

class _CourseDetailPageState extends State<CourseDetailPage> {
  bool descOpen = true;
  bool modulesOpen = false;
  bool attachmentsOpen = false;
  bool certOpen = false;
  bool quizOpen = false;

  bool _isLoading = true;
  Map<String, dynamic>? _formacaoData;
  Map<String, dynamic>? _inscricaoData;
  List<Map<String, dynamic>> _modulos = [];
  List<Map<String, dynamic>> _todosAnexos = [];
  bool _quizRespondido = false;
  bool _temQuiz = false;
  bool _certificadoDisponivel = false;
  String? _certificadoUrl;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadFormacaoDetalhes();
  }

  Future<void> _loadFormacaoDetalhes() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      final data = await formacaoService.getFormacaoDetalhes(widget.formacaoId);

      if (data != null) {
        // Extrai dados da formação
        final formacao = data['formacao'] as Map<String, dynamic>?;
        final modulos = data['modulos'] as List<dynamic>? ?? [];
        final inscricao = data['inscricao'] as Map<String, dynamic>?;
        final quizRespondido = data['quiz_respondido'] as bool? ?? false;
        final temQuiz = data['tem_quiz'] as bool? ?? false;
        final certificadoDisponivel =
            data['certificado_disponivel'] as bool? ?? false;
        final certificadoUrl = data['certificado_url'] as String?;

        // Coleta todos os anexos de todas as aulas
        List<Map<String, dynamic>> todosAnexos = [];
        for (var modulo in modulos) {
          final aulas = modulo['aulas'] as List<dynamic>? ?? [];
          for (var aula in aulas) {
            final anexos = aula['anexos'] as List<dynamic>? ?? [];
            for (var anexo in anexos) {
              todosAnexos.add({
                ...anexo as Map<String, dynamic>,
                'aula_titulo': aula['titulo'],
                'modulo_titulo': modulo['titulo'],
              });
            }
          }
        }

        setState(() {
          _formacaoData = formacao;
          _modulos = modulos.map((m) => m as Map<String, dynamic>).toList();
          _inscricaoData = inscricao;
          _quizRespondido = quizRespondido;
          _temQuiz = temQuiz;
          _certificadoDisponivel = certificadoDisponivel;
          _certificadoUrl = certificadoUrl;
          _todosAnexos = todosAnexos;
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = 'Não foi possível carregar os detalhes';
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar detalhes: $e');
      setState(() {
        _errorMessage = 'Erro ao carregar dados';
        _isLoading = false;
      });
    }
  }

  /// Verifica se um módulo está concluído (todas as aulas foram assistidas)
  bool _isModuloConcluido(Map<String, dynamic> modulo) {
    // Primeiro tenta usar o campo 'concluido' da API se disponível
    if (modulo.containsKey('concluido')) {
      final concluido = modulo['concluido'];
      if (concluido is bool) {
        return concluido;
      }
      if (concluido is int) {
        return concluido == 1;
      }
    }

    // Fallback: verifica se todas as aulas foram assistidas
    final aulas = modulo['aulas'] as List<dynamic>? ?? [];
    if (aulas.isEmpty) return false;

    // Verifica se todas as aulas foram assistidas
    for (var aula in aulas) {
      final assistida = aula['assistida'] as bool? ?? false;
      if (!assistida) {
        return false;
      }
    }
    return true;
  }

  String _formatDuration(dynamic minutes) {
    if (minutes == null) return '';
    final min = int.tryParse(minutes.toString()) ?? 0;
    if (min < 60) return '$min min';
    final hours = min ~/ 60;
    final remainingMin = min % 60;
    if (remainingMin == 0) return '${hours}h';
    return '${hours}h ${remainingMin}min';
  }

  String _getFileIcon(String? nome) {
    if (nome == null) return 'assets/images/arquivo.png';
    final lower = nome.toLowerCase();
    // Detecta imagens
    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.bmp')) {
      return 'assets/images/arquivo.png';
    }
    if (lower.endsWith('.pdf')) return 'assets/images/a_documento.png';
    if (lower.endsWith('.pptx') || lower.endsWith('.ppt'))
      return 'assets/images/lousa_subindo.png';
    if (lower.endsWith('.xlsx') || lower.endsWith('.xls'))
      return 'assets/images/planilha.png';
    if (lower.endsWith('.docx') || lower.endsWith('.doc'))
      return 'assets/images/doc.png';
    return 'assets/images/arquivo.png';
  }

  bool _isImageFile(String? nome) {
    if (nome == null) return false;
    final lower = nome.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.bmp');
  }

  String _getFileType(String? nome) {
    if (nome == null) return 'Arquivo';
    final lower = nome.toLowerCase();
    if (lower.endsWith('.pdf')) return 'Arquivo PDF';
    if (lower.endsWith('.pptx')) return 'Arquivo PPTX';
    if (lower.endsWith('.ppt')) return 'Arquivo PPT';
    if (lower.endsWith('.xlsx')) return 'Arquivo XLSX';
    if (lower.endsWith('.xls')) return 'Arquivo XLS';
    if (lower.endsWith('.docx')) return 'Arquivo DOCX';
    if (lower.endsWith('.doc')) return 'Arquivo DOC';
    if (lower.endsWith('.mp4')) return 'Vídeo MP4';
    return 'Arquivo';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Column(
        children: [
          Padding(
            padding:
                const EdgeInsets.only(top: 24, left: 8, right: 8, bottom: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, size: 22),
                  onPressed: widget.onBack,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const Expanded(
            child: Center(
              child: CircularProgressIndicator(color: Colors.black),
            ),
          ),
        ],
      );
    }

    if (_errorMessage != null) {
      return Column(
        children: [
          Padding(
            padding:
                const EdgeInsets.only(top: 24, left: 8, right: 8, bottom: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, size: 22),
                  onPressed: widget.onBack,
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(_errorMessage!,
                      style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadFormacaoDetalhes,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final descricao = _formacaoData?['descricao'] ?? '';
    final instrucoes = _formacaoData?['instrucoes'] ?? '';
    final dataExpiracao = _formacaoData?['data_expiracao'];
    // Usa o progresso da API (baseado em aulas assistidas)
    final progressoAtual = _inscricaoData?['progresso_atual'] as int? ?? 0;
    final progressoTotal = _inscricaoData?['progresso_total'] as int? ?? 0;
    // Quiz só aparece se: progresso_atual >= progresso_total E tem_quiz é true E quiz_respondido é false
    final quizDisponivel = _temQuiz && 
        progressoAtual >= progressoTotal && 
        !_quizRespondido;
    final acertoMinimo = _formacaoData?['acerto_minimo'];
    final prazoResponder = _formacaoData?['prazo_responder'];
    final aproveitamento = _inscricaoData?['aproveitamento'];
    final statusInscricao = _inscricaoData?['status'] ?? 'cursando';

    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.only(top: 24, left: 8, right: 8, bottom: 8),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 22),
                onPressed: widget.onBack,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _formacaoData?['nome'] ?? widget.title,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),

        // Barra de progresso
        if (progressoTotal > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Progresso: $progressoAtual/$progressoTotal ${progressoTotal == 1 ? 'aula' : 'aulas'}',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.black54,
                      ),
                    ),
                    Text(
                      '${((progressoAtual / progressoTotal) * 100).round()}%',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFFC107),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value:
                      progressoTotal > 0 ? progressoAtual / progressoTotal : 0,
                  backgroundColor: const Color(0xFFFFF3C7),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Color(0xFFFFC107)),
                  minHeight: 6,
                ),
                if (aproveitamento != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Aproveitamento: $aproveitamento%',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: Colors.black45,
                    ),
                  ),
                ],
              ],
            ),
          ),

        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 0),
            children: [
              // Descrição
              _buildSection(
                title: 'Descrição',
                isOpen: descOpen,
                onTap: () => setState(() => descOpen = !descOpen),
                child: descOpen
                    ? Padding(
                        padding: const EdgeInsets.only(
                            left: 16, right: 16, bottom: 12, top: 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              descricao.isNotEmpty
                                  ? descricao
                                  : 'Sem descrição disponível.',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                color: Colors.black54,
                              ),
                            ),
                            if (instrucoes.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              const Text(
                                'Instruções:',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                instrucoes,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                            if (dataExpiracao != null) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  const Icon(Icons.event,
                                      size: 16, color: Colors.black45),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Expira em: $dataExpiracao',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      color: Colors.black45,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      )
                    : null,
              ),
              const Divider(height: 0, thickness: 1, color: Color(0xFFF0F0F0)),

              // Módulos
              _buildSection(
                title: 'Módulos (${_modulos.length})',
                isOpen: modulesOpen,
                onTap: () => setState(() => modulesOpen = !modulesOpen),
                child: modulesOpen ? _buildModulosReais() : null,
              ),
              const Divider(height: 0, thickness: 1, color: Color(0xFFF0F0F0)),

              // Anexos
              _buildSection(
                title: 'Anexos (${_todosAnexos.length})',
                isOpen: attachmentsOpen,
                onTap: () => setState(() => attachmentsOpen = !attachmentsOpen),
                child: attachmentsOpen ? _buildAnexosReais() : null,
              ),
              const Divider(height: 0, thickness: 1, color: Color(0xFFF0F0F0)),

              // Quiz (se disponível)
              if (quizDisponivel)
                _buildSection(
                  title: 'Quiz ${_quizRespondido ? '(Respondido)' : ''}',
                  isOpen: quizOpen,
                  onTap: () => setState(() => quizOpen = !quizOpen),
                  child: quizOpen
                      ? _buildQuizInfo(acertoMinimo, prazoResponder)
                      : null,
                ),
              if (quizDisponivel)
                const Divider(
                    height: 0, thickness: 1, color: Color(0xFFF0F0F0)),

              // Certificado
              _buildSection(
                title: 'Certificado',
                isOpen: certOpen,
                onTap: () => setState(() => certOpen = !certOpen),
                child: certOpen ? _buildCertificadoInfo(statusInscricao) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSection({
    required String title,
    required bool isOpen,
    required VoidCallback onTap,
    Widget? child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          title: Text(
            title,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black,
            ),
          ),
          trailing: Icon(
            isOpen ? Icons.expand_less : Icons.chevron_right,
            color: Colors.black,
          ),
          onTap: onTap,
        ),
        if (child != null) child,
      ],
    );
  }

  Widget _buildModulosReais() {
    if (_modulos.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'Nenhum módulo disponível',
          style: TextStyle(color: Colors.black54),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(left: 32, right: 8, bottom: 8),
      child: Column(
        children: [
          for (int i = 0; i < _modulos.length; i++)
            _buildModuloItem(i, _modulos[i]),
        ],
      ),
    );
  }

  Widget _buildModuloItem(int index, Map<String, dynamic> modulo) {
    final titulo = modulo['titulo'] ?? 'Módulo ${index + 1}';
    final aulas = modulo['aulas'] as List<dynamic>? ?? [];
    final totalAulas = modulo['total_aulas'] ?? aulas.length;
    final temVideo = modulo['tem_video'] == true;
    final temArquivos = modulo['tem_arquivos'] == true;
    final isConcluido = _isModuloConcluido(modulo);

    // Calcula duração total do módulo
    int duracaoTotal = 0;
    for (var aula in aulas) {
      duracaoTotal += (aula['tempo_estudo'] as int? ?? 0);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          _showModuleAulasBottomSheet(context, modulo);
        },
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color:
                          isConcluido ? const Color(0xFFFFC107) : Colors.white,
                      border: Border.all(
                        color: const Color(0xFFFFC107),
                        width: 2,
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                  if (index < _modulos.length - 1)
                    Container(
                      width: 2,
                      height: 40,
                      color: const Color(0xFFFFC107),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight:
                            isConcluido ? FontWeight.w700 : FontWeight.w500,
                        color: isConcluido ? Colors.black : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.access_time,
                            size: 14, color: Colors.black38),
                        const SizedBox(width: 4),
                        Text(
                          _formatDuration(duracaoTotal),
                          style: const TextStyle(
                              fontSize: 13, color: Colors.black38),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '$totalAulas ${totalAulas == 1 ? 'aula' : 'aulas'}',
                          style: const TextStyle(
                              fontSize: 13, color: Colors.black38),
                        ),
                        if (temVideo) ...[
                          const SizedBox(width: 8),
                          const Icon(Icons.videocam,
                              size: 14, color: Colors.black38),
                        ],
                        if (temArquivos) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.attach_file,
                              size: 14, color: Colors.black38),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.black38),
            ],
          ),
        ),
      ),
    );
  }

  void _showModuleAulasBottomSheet(
      BuildContext context, Map<String, dynamic> modulo) {
    final aulas = modulo['aulas'] as List<dynamic>? ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _ModuleAulasSheet(
          modulo: modulo,
          aulas: aulas.map((a) => a as Map<String, dynamic>).toList(),
          onAulaTap: (aula) {
            Navigator.of(context).pop();
            _showAulaVideoBottomSheet(context, aula, modulo['titulo'] ?? '');
          },
        );
      },
    );
  }

  void _showAulaVideoBottomSheet(
      BuildContext context, Map<String, dynamic> aula, String moduloTitulo) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _AulaVideoSheet(
          aula: aula,
          moduloTitulo: moduloTitulo,
          onAulaConcluida: () {
            // Recarrega os detalhes do curso após concluir a aula
            _loadFormacaoDetalhes();
          },
        );
      },
    );
  }

  Widget _buildAnexosReais() {
    if (_todosAnexos.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'Nenhum anexo disponível',
          style: TextStyle(color: Colors.black54),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 8, bottom: 8),
      child: Column(
        children: _todosAnexos.map((anexo) {
          final nome = anexo['nome'] ?? 'Arquivo';
          final caminho = anexo['caminho'] ?? '';
          final aulaTitulo = anexo['aula_titulo'] ?? '';

          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _isImageFile(nome)
                ? const Icon(
                    Icons.image,
                    size: 32,
                    color: Color(0xFF3D8FEF),
                  )
                : Image.asset(
                    _getFileIcon(nome),
                    width: 32,
                    height: 32,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(Icons.insert_drive_file,
                          size: 32, color: Colors.black54);
                    },
                  ),
            title: Text(
              nome,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.black,
                decoration: TextDecoration.underline,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.folder_outlined,
                        size: 14, color: Colors.black38),
                    const SizedBox(width: 4),
                    Text(
                      _getFileType(nome),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
                if (aulaTitulo.isNotEmpty)
                  Text(
                    'Aula: $aulaTitulo',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      color: Colors.black38,
                    ),
                  ),
              ],
            ),
            onTap: () async {
              // Abrir anexo no navegador externo
              final url = caminho.startsWith('http')
                  ? caminho
                  : '${ApiConstants.baseUrl}/$caminho';
              debugPrint('📎 Abrindo anexo: $url');
              try {
                final uri = Uri.parse(url);
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              } catch (e) {
                debugPrint('❌ Erro ao abrir anexo: $e');
                // Tenta abrir mesmo em caso de erro
                try {
                  final uri = Uri.parse(url);
                  await launchUrl(uri, mode: LaunchMode.platformDefault);
                } catch (e2) {
                  debugPrint('❌ Erro ao abrir anexo (tentativa 2): $e2');
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Erro ao abrir anexo'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              }
            },
          );
        }).toList(),
      ),
    );
  }

  Widget _buildQuizInfo(dynamic acertoMinimo, dynamic prazoResponder) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_quizRespondido)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFE6F9ED),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle, color: Color(0xFF1BC47D), size: 18),
                  SizedBox(width: 6),
                  Text(
                    'Quiz já respondido',
                    style: TextStyle(
                      color: Color(0xFF1BC47D),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            const Text(
              'Complete o quiz para finalizar a formação',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: Colors.black54,
              ),
            ),
            if (acertoMinimo != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.check_circle_outline,
                      size: 16, color: Colors.black45),
                  const SizedBox(width: 4),
                  Text(
                    'Acerto mínimo: $acertoMinimo%',
                    style: const TextStyle(fontSize: 13, color: Colors.black45),
                  ),
                ],
              ),
            ],
            if (prazoResponder != null && prazoResponder > 0) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.timer, size: 16, color: Colors.black45),
                  const SizedBox(width: 4),
                  Text(
                    'Prazo: $prazoResponder minutos',
                    style: const TextStyle(fontSize: 13, color: Colors.black45),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  // Navegar para o quiz
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => FormacaoQuizPage(
                        formacaoId: widget.formacaoId,
                        formacaoNome: _formacaoData?['nome'] ?? '',
                        onQuizCompleted: () {
                          // Recarrega os detalhes após completar o quiz
                          _loadFormacaoDetalhes();
                        },
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text(
                  'Iniciar Quiz',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCertificadoInfo(String status) {
    // Verifica se todos os módulos foram concluídos
    final todosModulosConcluidos = _modulos.isNotEmpty &&
        _modulos.every((modulo) => _isModuloConcluido(modulo));

    // Verifica se há quiz e se foi respondido
    final temQuiz = _temQuiz;
    final quizCompleto = !temQuiz || _quizRespondido;

    // Verifica se tudo está realmente concluído
    final tudoConcluido = todosModulosConcluidos && quizCompleto;

    // Usa o valor da API se disponível, senão calcula localmente
    final certificadoDisponivelFinal = (_certificadoDisponivel &&
            _certificadoUrl != null &&
            _certificadoUrl!.isNotEmpty) ||
        (tudoConcluido &&
            _certificadoUrl != null &&
            _certificadoUrl!.isNotEmpty);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (tudoConcluido && certificadoDisponivelFinal) ...[
            const Text(
              'Parabéns! Você concluiu esta formação.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  _baixarCertificado();
                },
                icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                label: const Text(
                  'Baixar Certificado',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1BC47D),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ] else if (tudoConcluido && !certificadoDisponivelFinal) ...[
            const Row(
              children: [
                Icon(Icons.info_outline, size: 20, color: Colors.orange),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Parabéns! Você concluiu esta formação. O certificado estará disponível em breve.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: Colors.black54,
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                const Icon(Icons.lock_outline, size: 20, color: Colors.black38),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    !todosModulosConcluidos && !quizCompleto
                        ? 'Complete todos os módulos e o quiz para desbloquear o certificado.'
                        : !todosModulosConcluidos
                            ? 'Complete todos os módulos para desbloquear o certificado.'
                            : 'Complete o quiz para desbloquear o certificado.',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: Colors.black54,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _baixarCertificado() async {
    if (_certificadoUrl == null || _certificadoUrl!.isEmpty) {
      return;
    }

    try {
      final uri = Uri.parse(_certificadoUrl!);
      // Abre o certificado no navegador externo
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      debugPrint('📜 Certificado aberto no navegador: $_certificadoUrl');
    } catch (e) {
      debugPrint('❌ Erro ao abrir certificado: $e');
      // Tenta abrir mesmo em caso de erro
      try {
        final uri = Uri.parse(_certificadoUrl!);
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (e2) {
        debugPrint('❌ Erro ao abrir certificado (tentativa 2): $e2');
      }
    }
  }
}

// Sheet para exibir lista de aulas de um módulo
class _ModuleAulasSheet extends StatelessWidget {
  final Map<String, dynamic> modulo;
  final List<Map<String, dynamic>> aulas;
  final void Function(Map<String, dynamic>) onAulaTap;

  const _ModuleAulasSheet({
    required this.modulo,
    required this.aulas,
    required this.onAulaTap,
  });

  String _formatDuration(dynamic minutes) {
    if (minutes == null) return '';
    final min = int.tryParse(minutes.toString()) ?? 0;
    if (min < 60) return '$min min';
    final hours = min ~/ 60;
    final remainingMin = min % 60;
    if (remainingMin == 0) return '${hours}h';
    return '${hours}h ${remainingMin}min';
  }

  @override
  Widget build(BuildContext context) {
    final titulo = modulo['titulo'] ?? 'Módulo';

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, size: 22),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      titulo,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${aulas.length} ${aulas.length == 1 ? 'aula' : 'aulas'}',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: Color(0xFFF0F0F0)),
              const SizedBox(height: 8),

              // Lista de aulas
              Expanded(
                child: aulas.isEmpty
                    ? const Center(
                        child: Text(
                          'Nenhuma aula disponível',
                          style: TextStyle(color: Colors.black54),
                        ),
                      )
                    : ListView.builder(
                        itemCount: aulas.length,
                        itemBuilder: (context, index) {
                          final aula = aulas[index];
                          final aulaTitulo =
                              aula['titulo'] ?? 'Aula ${index + 1}';
                          final tempoEstudo = aula['tempo_estudo'];
                          final temVideo = aula['tem_video'] == true;
                          final totalVideos = aula['total_videos'] ?? 0;
                          final totalArquivos = aula['total_arquivos'] ?? 0;

                          return GestureDetector(
                            onTap: () => onAulaTap(aula),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Color(0xFFF0F0F0)),
                                ),
                              ),
                              child: Row(
                                children: [
                                  // Ícone de play ou número
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: temVideo
                                          ? const Color(0xFFFFF3C7)
                                          : const Color(0xFFF4F4F4),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      temVideo
                                          ? Icons.play_arrow
                                          : Icons.article,
                                      color: temVideo
                                          ? const Color(0xFFFFC107)
                                          : Colors.black38,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),

                                  // Informações da aula
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          aulaTitulo,
                                          style: const TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.black,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            if (tempoEstudo != null) ...[
                                              const Icon(Icons.access_time,
                                                  size: 14,
                                                  color: Colors.black38),
                                              const SizedBox(width: 4),
                                              Text(
                                                _formatDuration(tempoEstudo),
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.black38,
                                                ),
                                              ),
                                            ],
                                            if (totalVideos > 0) ...[
                                              const SizedBox(width: 12),
                                              const Icon(Icons.videocam,
                                                  size: 14,
                                                  color: Colors.black38),
                                              const SizedBox(width: 2),
                                              Text(
                                                '$totalVideos',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.black38,
                                                ),
                                              ),
                                            ],
                                            if (totalArquivos > 0) ...[
                                              const SizedBox(width: 8),
                                              const Icon(Icons.attach_file,
                                                  size: 14,
                                                  color: Colors.black38),
                                              const SizedBox(width: 2),
                                              Text(
                                                '$totalArquivos',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.black38,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),

                                  const Icon(Icons.chevron_right,
                                      color: Colors.black38),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Sheet para exibir vídeo e detalhes de uma aula
class _AulaVideoSheet extends StatefulWidget {
  final Map<String, dynamic> aula;
  final String moduloTitulo;
  final VoidCallback? onAulaConcluida;

  const _AulaVideoSheet({
    required this.aula,
    required this.moduloTitulo,
    this.onAulaConcluida,
  });

  @override
  State<_AulaVideoSheet> createState() => _AulaVideoSheetState();
}

class _AulaVideoSheetState extends State<_AulaVideoSheet> {
  VideoPlayerController? _controller;
  bool _isVideoInitialized = false;
  bool _isVideoError = false;
  bool descOpen = true;
  bool attachmentsOpen = false;
  bool _isConcluindo = false;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  void _initializeVideo() {
    final videos = widget.aula['videos'] as List<dynamic>? ?? [];

    if (videos.isNotEmpty) {
      final primeiroVideo = videos[0] as Map<String, dynamic>;
      final caminho = primeiroVideo['caminho'] as String? ?? '';

      if (caminho.isNotEmpty) {
        final videoUrl = caminho.startsWith('http')
            ? caminho
            : '${ApiConstants.baseUrl}/$caminho';

        debugPrint('🎬 Inicializando vídeo: $videoUrl');

        _controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl))
          ..initialize().then((_) {
            if (mounted) {
              setState(() {
                _isVideoInitialized = true;
              });
            }
          }).catchError((error) {
            debugPrint('❌ Erro ao carregar vídeo: $error');
            if (mounted) {
              setState(() {
                _isVideoError = true;
              });
            }
          });
      }
    }
  }

  Future<void> _concluirAula() async {
    setState(() {
      _isConcluindo = true;
    });

    try {
      final aulaId = widget.aula['id'];
      if (aulaId == null) {
        if (mounted) {
          setState(() {
            _isConcluindo = false;
          });
        }
        return;
      }

      final aulaIdInt =
          aulaId is int ? aulaId : int.tryParse(aulaId.toString());
      if (aulaIdInt == null) {
        if (mounted) {
          setState(() {
            _isConcluindo = false;
          });
        }
        return;
      }

      // Calcula tempo assistido se o vídeo foi inicializado
      int? tempoAssistido;
      if (_controller != null && _isVideoInitialized) {
        final posicao = _controller!.value.position;
        tempoAssistido = posicao.inSeconds;
      }

      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      final result = await formacaoService.marcarAulaComoConcluida(
        aulaIdInt,
        tempoAssistido: tempoAssistido,
      );

      if (!mounted) return;

      if (result != null) {
        // Fecha o modal
        Navigator.of(context).pop(true);

        // Chama o callback para recarregar os dados
        if (widget.onAulaConcluida != null) {
          widget.onAulaConcluida!();
        }
      } else {
        if (mounted) {
          setState(() {
            _isConcluindo = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isConcluindo = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  String _getFileIcon(String? nome) {
    if (nome == null) return 'assets/images/arquivo.png';
    final lower = nome.toLowerCase();
    // Detecta imagens
    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.bmp')) {
      return 'assets/images/arquivo.png';
    }
    if (lower.endsWith('.pdf')) return 'assets/images/a_documento.png';
    if (lower.endsWith('.pptx') || lower.endsWith('.ppt'))
      return 'assets/images/lousa_subindo.png';
    if (lower.endsWith('.xlsx') || lower.endsWith('.xls'))
      return 'assets/images/planilha.png';
    if (lower.endsWith('.docx') || lower.endsWith('.doc'))
      return 'assets/images/doc.png';
    return 'assets/images/arquivo.png';
  }

  bool _isImageFile(String? nome) {
    if (nome == null) return false;
    final lower = nome.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.bmp');
  }

  String _getFileType(String? nome) {
    if (nome == null) return 'Arquivo';
    final lower = nome.toLowerCase();
    if (lower.endsWith('.pdf')) return 'Arquivo PDF';
    if (lower.endsWith('.pptx')) return 'Arquivo PPTX';
    if (lower.endsWith('.xlsx')) return 'Arquivo XLSX';
    if (lower.endsWith('.docx')) return 'Arquivo DOCX';
    return 'Arquivo';
  }

  Widget _buildSection({
    required String title,
    required bool isOpen,
    required VoidCallback onTap,
    Widget? child,
    bool showDivider = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 0),
          title: Text(
            title,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Colors.black,
            ),
          ),
          trailing: Icon(
            isOpen ? Icons.expand_less : Icons.chevron_right,
            color: Colors.black,
          ),
          onTap: onTap,
        ),
        if (child != null) child,
        if (showDivider)
          const Divider(height: 0, thickness: 1, color: Color(0xFFF0F0F0)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final titulo = widget.aula['titulo'] ?? 'Aula';
    final introducao = widget.aula['introducao'] ?? '';
    final anexos = widget.aula['anexos'] as List<dynamic>? ?? [];
    final videos = widget.aula['videos'] as List<dynamic>? ?? [];
    final temVideo = videos.isNotEmpty;

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.85,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, size: 24),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: Colors.black,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (widget.moduloTitulo.isNotEmpty)
                            Text(
                              widget.moduloTitulo,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                color: Colors.black45,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Player de vídeo
                if (temVideo)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: AspectRatio(
                      aspectRatio: _isVideoInitialized && _controller != null
                          ? _controller!.value.aspectRatio
                          : 16 / 9,
                      child: _isVideoError
                          ? Container(
                              color: Colors.black12,
                              child: const Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.error_outline,
                                        size: 48, color: Colors.black38),
                                    SizedBox(height: 8),
                                    Text(
                                      'Erro ao carregar vídeo',
                                      style: TextStyle(color: Colors.black54),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : _isVideoInitialized && _controller != null
                              ? Stack(
                                  alignment: Alignment.bottomCenter,
                                  children: [
                                    VideoPlayer(_controller!),
                                    _ControlsOverlay(
                                      controller: _controller!,
                                      onFullscreenPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                VideoFullscreenPage(
                                              controller: _controller!,
                                              titulo: widget.aula['titulo'] ??
                                                  'Aula',
                                            ),
                                            fullscreenDialog: true,
                                          ),
                                        );
                                      },
                                    ),
                                    VideoProgressIndicator(_controller!,
                                        allowScrubbing: true),
                                  ],
                                )
                              : Container(
                                  color: Colors.black12,
                                  child: const Center(
                                    child: CircularProgressIndicator(
                                      color: Color(0xFFFFC107),
                                    ),
                                  ),
                                ),
                    ),
                  )
                else
                  Container(
                    height: 180,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F4F4),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.article, size: 48, color: Colors.black26),
                          SizedBox(height: 8),
                          Text(
                            'Aula sem vídeo',
                            style: TextStyle(color: Colors.black45),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 18),

                // Seção Descrição/Introdução
                _buildSection(
                  title: 'Descrição',
                  isOpen: descOpen,
                  onTap: () => setState(() => descOpen = !descOpen),
                  showDivider: true,
                  child: descOpen
                      ? Padding(
                          padding: const EdgeInsets.only(
                              bottom: 12, left: 8, right: 8),
                          child: Text(
                            introducao.isNotEmpty
                                ? introducao
                                : 'Sem descrição disponível para esta aula.',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              color: Colors.black54,
                            ),
                          ),
                        )
                      : null,
                ),

                // Seção Anexos
                if (anexos.isNotEmpty)
                  _buildSection(
                    title: 'Anexos (${anexos.length})',
                    isOpen: attachmentsOpen,
                    onTap: () =>
                        setState(() => attachmentsOpen = !attachmentsOpen),
                    showDivider: false,
                    child: attachmentsOpen
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              children: anexos.map((anexo) {
                                final anexoMap = anexo as Map<String, dynamic>;
                                final nome = anexoMap['nome'] ?? 'Arquivo';
                                final caminho = anexoMap['caminho'] ?? '';

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.04),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: GestureDetector(
                                    onTap: () async {
                                      // Abrir anexo no navegador externo
                                      final url = caminho.startsWith('http')
                                          ? caminho
                                          : '${ApiConstants.baseUrl}/$caminho';
                                      debugPrint('📎 Abrindo anexo: $url');
                                      try {
                                        final uri = Uri.parse(url);
                                        await launchUrl(uri,
                                            mode:
                                                LaunchMode.externalApplication);
                                      } catch (e) {
                                        debugPrint('❌ Erro ao abrir anexo: $e');
                                        // Tenta abrir mesmo em caso de erro
                                        try {
                                          final uri = Uri.parse(url);
                                          await launchUrl(uri,
                                              mode: LaunchMode.platformDefault);
                                        } catch (e2) {
                                          debugPrint(
                                              '❌ Erro ao abrir anexo (tentativa 2): $e2');
                                          if (mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              const SnackBar(
                                                content:
                                                    Text('Erro ao abrir anexo'),
                                                backgroundColor: Colors.red,
                                              ),
                                            );
                                          }
                                        }
                                      }
                                    },
                                    child: Row(
                                      children: [
                                        _isImageFile(nome)
                                            ? const Icon(
                                                Icons.image,
                                                size: 28,
                                                color: Color(0xFF3D8FEF),
                                              )
                                            : Image.asset(
                                                _getFileIcon(nome),
                                                width: 28,
                                                height: 28,
                                                errorBuilder: (context, error,
                                                    stackTrace) {
                                                  return const Icon(
                                                      Icons.insert_drive_file,
                                                      size: 28,
                                                      color: Colors.black54);
                                                },
                                              ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                nome,
                                                style: const TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.black,
                                                  decoration:
                                                      TextDecoration.underline,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _getFileType(nome),
                                                style: const TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 13,
                                                  color: Colors.black54,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(Icons.download,
                                            color: Colors.black38),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          )
                        : null,
                  ),

                // Botão próxima aula
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isConcluindo ? null : _concluirAula,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      elevation: 0,
                    ),
                    child: _isConcluindo
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Concluir aula',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ControlsOverlay extends StatelessWidget {
  const _ControlsOverlay({
    required this.controller,
    this.onFullscreenPressed,
  });
  final VideoPlayerController controller;
  final VoidCallback? onFullscreenPressed;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Align(
          alignment: Alignment.bottomLeft,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              IconButton(
                icon: Icon(
                  controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                  size: 28,
                ),
                onPressed: () {
                  controller.value.isPlaying
                      ? controller.pause()
                      : controller.play();
                },
              ),
              const SizedBox(width: 8),
              IconButton(
                icon:
                    const Icon(Icons.volume_up, color: Colors.white, size: 26),
                onPressed: () {},
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white, size: 26),
                onPressed: () {
                  controller.seekTo(Duration.zero);
                  controller.play();
                },
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.bottomRight,
          child: IconButton(
            icon: const Icon(Icons.fullscreen, color: Colors.white, size: 28),
            onPressed: onFullscreenPressed,
          ),
        ),
      ],
    );
  }
}

// Página de fullscreen para o vídeo
class VideoFullscreenPage extends StatefulWidget {
  final VideoPlayerController controller;
  final String titulo;

  const VideoFullscreenPage({
    super.key,
    required this.controller,
    required this.titulo,
  });

  @override
  State<VideoFullscreenPage> createState() => _VideoFullscreenPageState();
}

class _VideoFullscreenPageState extends State<VideoFullscreenPage> {
  bool _isControlsVisible = true;
  double _volume = 1.0;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    // Preserva o volume atual do vídeo
    _volume = widget.controller.value.volume;
    _isMuted = widget.controller.value.volume == 0.0;
    // Adiciona listener para atualizar UI quando o estado do vídeo mudar
    widget.controller.addListener(_videoListener);
    // Mostra controles ao entrar em fullscreen
    _isControlsVisible = true;
    // Esconde controles automaticamente após 3 segundos
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _isControlsVisible = false;
        });
      }
    });
    // Força orientação landscape ao entrar em fullscreen
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    // Esconde a barra de status e navegação
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _videoListener() {
    if (mounted) {
      setState(() {
        // Atualiza o estado quando o vídeo mudar (play/pause)
      });
    }
  }

  @override
  void dispose() {
    // Remove listener
    widget.controller.removeListener(_videoListener);
    // Restaura orientação ao sair
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    // Restaura a barra de status
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _toggleControls() {
    setState(() {
      _isControlsVisible = !_isControlsVisible;
    });
    // Esconde controles automaticamente após 3 segundos
    if (_isControlsVisible) {
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted && _isControlsVisible) {
          setState(() {
            _isControlsVisible = false;
          });
        }
      });
    }
  }

  void _togglePlayPause() {
    setState(() {
      if (widget.controller.value.isPlaying) {
        widget.controller.pause();
      } else {
        widget.controller.play();
      }
    });
    _toggleControls(); // Mostra controles ao tocar
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
      widget.controller.setVolume(_isMuted ? 0.0 : _volume);
    });
    _toggleControls(); // Mostra controles ao tocar
  }

  void _changeVolume(double value) {
    setState(() {
      _volume = value;
      if (!_isMuted) {
        widget.controller.setVolume(value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _toggleControls,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Vídeo em fullscreen
            Center(
              child: AspectRatio(
                aspectRatio: widget.controller.value.aspectRatio,
                child: VideoPlayer(widget.controller),
              ),
            ),
            // Barra de progresso sempre visível na parte inferior
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: VideoProgressIndicator(
                widget.controller,
                allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: Color(0xFFFFC107),
                  bufferedColor: Colors.white24,
                  backgroundColor: Colors.white12,
                ),
              ),
            ),
            // Controles que aparecem/desaparecem
            if (_isControlsVisible)
              Container(
                color: Colors.black26,
                child: Stack(
                  children: [
                    // Botão voltar no topo esquerdo
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 16,
                      left: 16,
                      child: IconButton(
                        icon: const Icon(
                          Icons.arrow_back,
                          color: Colors.white,
                          size: 32,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    // Título no topo (opcional)
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 16,
                      left: 64,
                      right: 16,
                      child: Text(
                        widget.titulo,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // Controles centrais (play/pause)
                    Center(
                      child: IconButton(
                        icon: Icon(
                          widget.controller.value.isPlaying
                              ? Icons.pause_circle_outline
                              : Icons.play_circle_outline,
                          color: Colors.white,
                          size: 64,
                        ),
                        onPressed: _togglePlayPause,
                      ),
                    ),
                    // Controles de volume na parte inferior direita
                    Positioned(
                      bottom: 60,
                      right: 16,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              _isMuted || _volume == 0
                                  ? Icons.volume_off
                                  : Icons.volume_up,
                              color: Colors.white,
                              size: 28,
                            ),
                            onPressed: _toggleMute,
                          ),
                          const SizedBox(height: 8),
                          RotatedBox(
                            quarterTurns: 3,
                            child: SizedBox(
                              width: 100,
                              child: Slider(
                                value: _volume,
                                onChanged: _changeVolume,
                                activeColor: const Color(0xFFFFC107),
                                inactiveColor: Colors.white24,
                              ),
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
      ),
    );
  }
}
