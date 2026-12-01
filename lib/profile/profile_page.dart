import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Restaurar import
import 'dart:ui'; // <<< Adicionar import para ImageFilter
import 'package:http/http.dart' as http;
import '../login/login_page.dart'; // Importe a página de login
import '../api/auth_service.dart';
import '../api/formacao_service.dart';
import '../services/preferences_service.dart';
import '../pages/my_exchanges_page.dart';
import '../pages/my_interactions_page.dart';
import '../pages/my_teams_page.dart';
import '../pages/messages_page.dart';
import '../widgets/skeleton_loader.dart';

import '../pages/support_page.dart';
import '../points/points_page.dart';
import '../widgets/user_points_display.dart';
import '../widgets/user_level_display.dart';
import '../widgets/user_points_progress.dart';
import '../widgets/notification_icon.dart';
import '../pages/my_courses_page.dart';

class ProfilePage extends StatefulWidget {
  final Function(int)? onNavigate;
  const ProfilePage({super.key, this.onNavigate});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  List<Map<String, dynamic>> _cursosEmAndamento = [];
  bool _isLoadingCursos = true;

  @override
  void initState() {
    super.initState();
    // Atualiza dados do usuário em background sem bloquear a UI
    _refreshUserDataInBackground();
    // Carrega cursos em andamento
    _loadCursosEmAndamento();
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

  Future<void> _loadCursosEmAndamento() async {
    setState(() {
      _isLoadingCursos = true;
    });

    try {
      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      final cursosApi = await formacaoService.getMeusCursos();

      setState(() {
        // Filtra apenas cursos em andamento (status "cursando")
        _cursosEmAndamento = cursosApi
            .where((curso) =>
                curso['status']?.toString().toLowerCase() == 'cursando')
            .take(3) // Limita a 3 cursos para preview
            .map((curso) => _mapCursoParaCard(curso))
            .toList();
        _isLoadingCursos = false;
      });
    } catch (e) {
      debugPrint('❌ Erro ao carregar cursos em andamento: $e');
      setState(() {
        _isLoadingCursos = false;
      });
    }
  }

  Map<String, dynamic> _mapCursoParaCard(Map<String, dynamic> cursoApi) {
    String? safeString(dynamic value) {
      if (value == null) return null;
      if (value is String) return value;
      return value.toString();
    }

    int safeInt(dynamic value, [int defaultValue = 0]) {
      if (value == null) return defaultValue;
      if (value is int) return value;
      if (value is String) {
        return int.tryParse(value) ?? defaultValue;
      }
      return defaultValue;
    }

    final progressoAtual = safeInt(cursoApi['progresso_atual']);
    final progressoTotal = safeInt(cursoApi['progresso_total']);
    final progressoTexto = progressoTotal > 0
        ? '$progressoAtual/$progressoTotal módulos'
        : 'Em andamento';

    // Formata duração
    String duracaoTexto = '';
    final duracao = safeString(cursoApi['duracao']);
    if (duracao != null && duracao.isNotEmpty) {
      duracaoTexto = duracao.contains('h') ? duracao : '$duracao h';
    }

    // Mapeia imagem (API retorna imagem_url com URL completa ou null)
    final imageUrl = safeString(cursoApi['imagem_url']);

    // Mapeia pontos e moeda
    final valor = safeInt(cursoApi['valor_a_ganhar'] ?? cursoApi['recompensa_valor'], 0);
    final moeda = safeString(cursoApi['recompensa_moeda']) ?? 'prata';
    
    // Ícone da moeda baseado no campo recompensa_moeda
    String valueIcon;
    if (moeda == 'ouro') {
      valueIcon = 'assets/images/estela.png';
    } else {
      valueIcon = 'assets/images/diamante.png';
    }

    return {
      'id': cursoApi['id'],
      'title': safeString(cursoApi['nome']) ?? '',
      'subtitle': progressoTexto,
      'duracao': duracaoTexto,
      'progresso_atual': progressoAtual,
      'progresso_total': progressoTotal,
      'formacao_id': cursoApi['id'],
      'image': imageUrl,
      'points': valor,
      'valueIcon': valueIcon,
    };
  }

  @override
  Widget build(BuildContext context) {
    final onNavigate = widget.onNavigate;
    // Restaurar SystemChrome
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0x0D333333),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );

    // Restaurar Scaffold e Stack
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        clipBehavior: Clip.none,
        children: [
          // Restaurar Container da barra de status
          Container(
            height: MediaQuery.of(context).viewPadding.top,
            color: const Color(0x0D333333),
          ),
          // Restaurar Column principal
          Column(
            children: [
              // <<< Copiar os 3 Containers do topo da Home aqui >>>
              Container(
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 8,
                  left: 16,
                  right: 16,
                  bottom: 8,
                ),
                color: const Color(0xFFF8F8F8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () {
                        // Atualiza dados do usuário ao clicar no avatar
                        _refreshUserDataInBackground();
                      },
                      child: const CircleAvatar(
                        radius: 20,
                        backgroundColor: Color(0xFFFFC27D),
                        child: Icon(Icons.person, color: Color(0xFFA62100)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const UserLevelDisplay(),
                    const Spacer(), // Ocupa espaço para alinhar notificação
                    UserPointsDisplay(
                      textColor: Color(0xFF333333),
                      onTap: () {
                        if (onNavigate != null) {
                          onNavigate(5);
                        }
                      },
                    ),
                    const Spacer(), // Ocupa espaço para alinhar notificação
                    NotificationIcon(onNavigate: onNavigate),
                  ],
                ),
              ),

              // Container com padding para o LevelProgressCard
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(
                    left: 35.0, right: 35.0, bottom: 30.0, top: 15),
                color: const Color(0xFFF8F8F8), // Cor de fundo da seção
                child: const LevelProgressCard(),
              ),
              // <<< Fim dos 3 Containers copiados >>>

              // Conteúdo principal do perfil (Scrollable)
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    debugPrint('🔄 Pull-to-refresh acionado no Perfil!');
                    _refreshUserDataInBackground();
                    await _loadCursosEmAndamento();
                  },
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _buildMenuContent(context),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMenuContent(BuildContext context) {
    return Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Seção "Continue de onde parou" (só mostra se tiver cursos em andamento)
          if (_cursosEmAndamento.isNotEmpty || _isLoadingCursos) ...[
            // Título "Continue de onde parou"
            const Padding(
              padding:
                  EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 12),
              child: Text(
                'Continue de onde parou',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
            ),

            // Cards de Continuação
            _isLoadingCursos
                ? const SizedBox(
                    height: 180,
                    child: HorizontalInteractionSkeletonList(itemCount: 3),
                  )
                : SizedBox(
                    height: 180,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: _cursosEmAndamento.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        // Se for o último item, mostrar "Ver todas"
                        if (i == _cursosEmAndamento.length) {
                          return Padding(
                            padding: const EdgeInsets.only(left: 12, right: 16),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  widget.onNavigate
                                      ?.call(13); // Navega para Meus Cursos
                                },
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  width: 80,
                                  height: 180,
                                  alignment: Alignment.center,
                                  child: const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Ver todas',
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
                          );
                        }

                        final curso = _cursosEmAndamento[i];
                        return _buildContinueCardFromApi(curso);
                      },
                    ),
                  ),
            const SizedBox(height: 16),
          ],

          // Seção RECOMPENSAS
          const Padding(
            padding: EdgeInsets.only(left: 16, top: 24, bottom: 8),
            child: Text(
              'RECOMPENSAS',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF666666),
                letterSpacing: 0.5,
              ),
            ),
          ),

          // Itens de Recompensas
          _buildMenuItem(
            context,
            'assets/images/estrela.png',
            'Meus Pontos',
            showDivider: true,
            onTapOverride: () => widget.onNavigate?.call(5),
          ),
          _buildMenuItem(
            context,
            'assets/images/chave.png',
            'Minhas Trocas',
            showDivider: false,
            onTapOverride: () => widget.onNavigate?.call(9),
          ),
          const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFEEEEEE),
          ),
          // Seção INTERAÇÕES E CURSOS
          const Padding(
            padding: EdgeInsets.only(left: 16, top: 15, bottom: 8),
            child: Text(
              'INTERAÇÕES E CURSOS',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF797085),
                letterSpacing: 0.5,
              ),
            ),
          ),

          // Itens de Interações e Cursos
          _buildMenuItem(
            context,
            'assets/images/sino.png',
            'Minhas Interações',
            showDivider: false,
            onTapOverride: () => widget.onNavigate?.call(6),
          ),
          _buildMenuItem(
            context,
            'assets/images/pc.png',
            'Meus Cursos',
            showDivider: false,
            onTapOverride: () => widget.onNavigate?.call(13),
          ),
          _buildMenuItem(
            context,
            'assets/images/estrela.png',
            'Minhas Equipes',
            showDivider: false,
            onTapOverride: () => widget.onNavigate?.call(7),
          ),
          const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFEEEEEE),
          ),
          // Seção INTERAÇÕES E CURSOS
          const Padding(
            padding: EdgeInsets.only(left: 16, top: 15, bottom: 8),
            child: Text(
              'Outros',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF797085),
                letterSpacing: 0.5,
              ),
            ),
          ),

          // Itens de Interações e Cursos
          _buildMenuItem(
            context,
            'assets/images/sino.png',
            'Mensagens',
            showDivider: false,
            onTapOverride: () => widget.onNavigate?.call(14),
          ),
          _buildMenuItem(
            context,
            'assets/images/pc.png',
            'Configurações',
            showDivider: false,
            onTapOverride: () => widget.onNavigate?.call(11),
          ),
          const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFEEEEEE),
          ),

          // Itens de Interações e Cursos
          _buildMenuItem(
            context,
            'assets/images/help.png',
            'Suporte',
            showDivider: false,
            onTapOverride: () => widget.onNavigate?.call(10),
          ),
          _buildMenuItem(
            context,
            'assets/images/sair.png',
            'Sair',
            showDivider: false,
            textColor: Color(0xFFAA2222),
          ),
        ],
      ),
    );
  }

  Widget _buildContinueCardFromApi(Map<String, dynamic> curso) {
    return _ContinueCourseCard(
      curso: curso,
      onTap: () {
        // Abre diretamente os detalhes do curso (muda o miolo igual ao "Retomar")
        final formacaoId = curso['id'];
        final cursoTitle = curso['title'] as String? ?? '';
        
        if (formacaoId != null) {
          final formacaoIdInt = formacaoId is int 
              ? formacaoId 
              : int.tryParse(formacaoId.toString());
          
          if (formacaoIdInt != null) {
            // Define o curso para abrir automaticamente
            MyCoursesPage.openCourse(formacaoIdInt, cursoTitle);
            // Navega para Meus Cursos (que vai abrir o curso automaticamente)
            widget.onNavigate?.call(13);
          } else {
            // Fallback: navega para Meus Cursos se o ID for inválido
            widget.onNavigate?.call(13);
          }
        } else {
          // Fallback: navega para Meus Cursos se não tiver ID
          widget.onNavigate?.call(13);
        }
      },
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: '',
      barrierColor: Colors.black.withOpacity(0.3),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, anim1, anim2) {
        bool isLoading = false;
        return StatefulBuilder(
          builder: (dialogContext, setState) {
            return GestureDetector(
              onTap: isLoading ? null : () => Navigator.of(context).pop(),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 4.0, sigmaY: 4.0),
                child: Material(
                  type: MaterialType.transparency,
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Log out',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF333333),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Tem a certeza de que quer sair? Terá de fazer login novamente para usar o aplicativo.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              color: Color(0xFF666666),
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: isLoading
                                      ? null
                                      : () => Navigator.of(context).pop(),
                                  style: ElevatedButton.styleFrom(
                                    elevation: 0,
                                    backgroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(25),
                                      side: const BorderSide(
                                          color: Color(0xFF0066FF)),
                                    ),
                                  ),
                                  child: const Text(
                                    'Voltar',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 16,
                                      color: Color(0xFF0066FF),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: isLoading
                                      ? null
                                      : () async {
                                          setState(() {
                                            isLoading = true;
                                          });
                                          await _handleLogout(context);
                                        },
                                  style: ElevatedButton.styleFrom(
                                    elevation: 0,
                                    backgroundColor: const Color(0xFF0066FF),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(25),
                                    ),
                                  ),
                                  child: isLoading
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                              Colors.white,
                                            ),
                                          ),
                                        )
                                      : const Text(
                                          'Sim',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 16,
                                            color: Colors.white,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    try {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚪 INICIANDO LOGOUT');
      debugPrint('═══════════════════════════════════════════');

      // Usar AuthService para fazer logout
      final authService = AuthService(http.Client());
      await authService.logout();

      debugPrint('✅ Logout realizado com sucesso!');
      debugPrint('🗑️ Dados da sessão limpos');
      debugPrint('═══════════════════════════════════════════');

      // Fechar o diálogo primeiro
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      // Navegar para a tela de login e remover todas as telas anteriores
      if (context.mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginPage()),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('❌ Erro ao fazer logout: $e');

      // Fechar o diálogo em caso de erro
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao fazer logout. Tente novamente.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildMenuItem(BuildContext context, String iconPath, String title,
      {required bool showDivider,
      Color? textColor,
      VoidCallback? onTapOverride}) {
    return Column(
      children: [
        InkWell(
          onTap: onTapOverride ??
              () {
                switch (title) {
                  case 'Meus Pontos':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const PontosPagina()),
                    );
                    break;
                  case 'Minhas Trocas':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const MyExchangesPage()),
                    );
                    break;
                  case 'Minhas Interações':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const MyInteractionsPage()),
                    );
                    break;
                  case 'Minhas Equipes':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const MyTeamsPage()),
                    );
                    break;
                  case 'Mensagens':
                    // Navegação já tratada pelo onTapOverride
                    break;
                  case 'Configurações':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const MessagesPage()),
                    );
                    break;
                  case 'Suporte':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const SupportPage()),
                    );
                    break;
                  case 'Sair':
                    _showLogoutDialog(context);
                    break;
                }
              },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Image.asset(
                  iconPath,
                  width: 24,
                  height: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    color: textColor ?? const Color(0xFF333333),
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.chevron_right,
                  color: textColor?.withOpacity(0.6) ?? const Color(0xFF666666),
                  size: 24,
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFEEEEEE),
          ),
      ],
    );
  }
}

// <<< Widget LevelProgressCard (agora StatefulWidget) >>>
class LevelProgressCard extends StatefulWidget {
  const LevelProgressCard({super.key});

  @override
  State<LevelProgressCard> createState() => _LevelProgressCardState();
}

class _LevelProgressCardState extends State<LevelProgressCard> {
  final GlobalKey _crownIconKey = GlobalKey();
  OverlayEntry? _overlayEntry;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          height: 200,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // --- Imagem do Selo ---
              Positioned(
                left: 0,
                top: 0,
                child: Image.asset(
                  'assets/images/SELO1.png',
                  width: 124,
                  height: 171,
                  fit: BoxFit.contain,
                ),
              ),

              // --- Coluna de Textos ---
              Positioned(
                left: 110, // Posição ajustada
                top: 0,
                right: 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SELO NÍVEL 2',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF888888),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    const Text(
                      'Está quase lá!',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 26,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                    ),
                    const SizedBox(height: 10.0),
                    const Text(
                      'Pontos restantes\npara completar:',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        color: Color(0xFF888888),
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4.0),
                    const UserRemainingPoints(
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                    ),
                  ],
                ),
              ),

              // --- Barra de Progresso e Textos Inferiores ---
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const UserPointsProgress(
                      progressBarColor: Color(0xFF2ECC71),
                      progressBarBackgroundColor: Color(0xFFD9D1C2),
                      progressBarHeight: 15.0,
                    ),

                    // Ícone da Coroa (sem área clicável)
                    Positioned(
                      right: -15,
                      top: -35,
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          // Container da Coroa
                          Container(
                            padding: const EdgeInsets.all(5.0),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: Color(0xFFFFC700), width: 1.0),
                              color: Color(0xFFFEFCF8),
                            ),
                            child: Image.asset(
                              'assets/images/coroa.png',
                              width: 25,
                              height: 25,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: 20,
                                  height: 20,
                                  color: Color(0xFFE0E0E0),
                                );
                              },
                            ),
                          ),
                          // Alerta
                          Positioned(
                            top: -10,
                            right: -10,
                            child: Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: const BoxDecoration(
                                color: Color(0xFFE74C3C),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.priority_high_rounded,
                                  color: Colors.white, size: 15),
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
        // Área clicável independente
        Positioned(
          right: -50,
          top: 130,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: _crownIconKey,
              onTap: () {
                print("CLIQUE DETECTADO NA ÁREA INDEPENDENTE");
                _showOverlay();
              },
              child: Container(
                width: 80,
                height: 70,
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(30),
                  // border: Border.all(color: Colors.red.withOpacity(0.5), width: 2),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showOverlay() {
    print("--- _showOverlay chamado ---"); // DEBUG

    if (_overlayEntry != null) {
      print("Overlay existente, removendo."); // DEBUG
      _removeOverlay();
      return;
    }

    if (_crownIconKey.currentContext == null) {
      print("ERRO: _crownIconKey.currentContext é nulo!"); // DEBUG
      return;
    }

    final RenderBox? renderBox =
        _crownIconKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) {
      print("ERRO: findRenderObject retornou nulo!"); // DEBUG
      return;
    }

    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);
    print("Ícone - Offset: $offset, Size: $size"); // DEBUG

    _overlayEntry = OverlayEntry(
      builder: (context) => Stack(
        children: [
          // Fundo com Blur
          Positioned.fill(
            child: GestureDetector(
              onTap: _removeOverlay,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 4.0, sigmaY: 4.0),
                child: Container(
                  color: Colors.black.withOpacity(0.3),
                ),
              ),
            ),
          ),
          // Tooltip posicionável independentemente
          Positioned(
            left: offset.dx - 200, // Ajuste estes valores para posicionar
            top: offset.dy - -70, // o tooltip onde desejar
            child: Material(
              color: Colors.transparent,
              child: _buildTooltipContent(),
            ),
          ),
        ],
      ),
    );

    try {
      Overlay.of(context).insert(_overlayEntry!);
      print("Overlay inserido com sucesso."); // DEBUG
    } catch (e) {
      print("ERRO ao inserir overlay: $e"); // DEBUG
    }
  }

  Widget _buildTooltipContent() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Triângulo posicionável
        Positioned(
          right: 15, // Ajuste para mover horizontalmente
          top:
              -8.1, // Ajuste para mover verticalmente (negativo para ficar acima)
          child: CustomPaint(
            size: const Size(16,
                8), // Base mais larga, altura menor para triângulo mais suave
            painter: TrianglePainter(
              color: Colors.black.withOpacity(0.85),
            ),
          ),
        ),
        // Container principal do tooltip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.85),
            borderRadius: BorderRadius.circular(8.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          constraints: const BoxConstraints(maxWidth: 250),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Conquiste o Selo Nível 2',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    color: Colors.white,
                    height: 1.4,
                  ),
                  children: [
                    TextSpan(
                      text: 'Tenha acesso a recompensas ',
                    ),
                    TextSpan(
                      text: 'melhores! ',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextSpan(
                      text: 'Quanto mais participas em cursos e interações, mais pontos ganhas para subir de Nível!',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    setState(() {
      _overlayEntry = null;
    });
  }
}

// Painter customizado para desenhar o triângulo
class TrianglePainter extends CustomPainter {
  final Color color;

  TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(size.width / 2, 0) // Ponto superior (ponta)
      ..lineTo(size.width, size.height) // Ponto inferior direito
      ..lineTo(0, size.height) // Ponto inferior esquerdo
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

/// Widget de card de curso para "Continue de onde parou" com o mesmo visual da home
class _ContinueCourseCard extends StatefulWidget {
  final Map<String, dynamic> curso;
  final VoidCallback onTap;

  const _ContinueCourseCard({
    required this.curso,
    required this.onTap,
  });

  @override
  State<_ContinueCourseCard> createState() => _ContinueCourseCardState();
}

class _ContinueCourseCardState extends State<_ContinueCourseCard> {
  bool _imageLoaded = false;
  bool _imageError = false;

  @override
  void initState() {
    super.initState();
    final imageUrl = widget.curso['image'] as String?;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      _checkImage();
    }
  }

  Future<void> _checkImage() async {
    try {
      final imageUrl = widget.curso['image'] as String?;
      if (imageUrl == null || imageUrl.isEmpty) return;

      final image = NetworkImage(imageUrl);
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
          debugPrint(
              '❌ Erro ao carregar imagem: $imageUrl, $exception');
          if (mounted) {
            setState(() {
              _imageError = true;
              _imageLoaded = false;
            });
          }
        },
      ));
    } catch (e) {
      debugPrint('❌ Erro ao verificar imagem: $e');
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
    final imageUrl = widget.curso['image'] as String?;
    final hasValidImage = imageUrl != null &&
        imageUrl.isNotEmpty &&
        _imageLoaded &&
        !_imageError;

    final points = widget.curso['points'] as int? ?? 0;
    final valueIcon = widget.curso['valueIcon'] as String? ?? 'assets/images/diamante.png';

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        width: 160,
        height: 140,
        margin: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: const Color(0xFFF4F4F4),
        ),
        child: Stack(
          children: [
            // Imagem de fundo
            if (imageUrl != null && imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  imageUrl,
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
                            valueIcon,
                            width: 16,
                            height: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '+$points',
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
                        const Icon(
                          Icons.access_time,
                          size: 14,
                          color: Color(0xFF3D8FEF),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          widget.curso['duracao'] as String? ?? '',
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
      ),
    );
  }
}
