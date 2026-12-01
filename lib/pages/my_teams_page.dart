import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/user_greeting.dart';
import '../widgets/skeleton_loader.dart';
import '../api/desafio_service.dart';
import '../api/auth_service.dart';
import 'sugestao_integracao_page.dart';
import 'dart:ui';

// ValueNotifier para notificar quando a página deve recarregar
final ValueNotifier<bool> _myTeamsPageRefreshNotifier = ValueNotifier<bool>(false);

class MyTeamsPage extends StatefulWidget {
  final Function(int)? onNavigate;
  const MyTeamsPage({Key? key, this.onNavigate}) : super(key: key);

  @override
  State<MyTeamsPage> createState() => _MyTeamsPageState();

  /// Método estático para forçar refresh da página
  static void refresh() {
    _myTeamsPageRefreshNotifier.value = !_myTeamsPageRefreshNotifier.value;
  }
}

class _MyTeamsPageState extends State<MyTeamsPage> {
  int selectedTab = 0; // Sempre inicia com "Todas" (índice 0)
  final List<String> tabs = [
    'Todas',
    'Sou Líder',
    'Sou Membro',
    'Pendentes',
  ];

  // Estados para carregar dados da API
  List<Map<String, dynamic>> _grupos = [];
  bool _isCarregando = false;
  String? _erro;
  DateTime? _lastLoadTime;
  bool _isFirstLoad = true;

  @override
  void initState() {
    super.initState();
    // Escuta notificações de refresh
    _myTeamsPageRefreshNotifier.addListener(_onRefreshNotified);
    // Sempre carrega os dados ao abrir a página
    _carregarMeusGrupos();
  }

  @override
  void dispose() {
    _myTeamsPageRefreshNotifier.removeListener(_onRefreshNotified);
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
      debugPrint('🔄 Página Minhas Equipas aberta - forçando recarregamento...');
      // Mostra skeleton enquanto carrega
      setState(() {
        _isCarregando = true;
        _grupos = []; // Limpa para mostrar skeleton
      });
      _carregarMeusGrupos();
    }
  }

  void _onRefreshNotified() {
    debugPrint('🔄 Minhas Equipas: Notificação de refresh recebida');
    // Mostra skeleton e recarrega dados
    setState(() {
      _isCarregando = true;
      _grupos = []; // Limpa para mostrar skeleton
    });
    _carregarMeusGrupos();
  }

  /// Remove o usuário de um grupo (líder, membro ou pendente)
  Future<void> _sairDoGrupo(int? conviteId) async {
    if (conviteId == null) return;

    try {
      final desafioService = DesafioService(http.Client(), AuthService(http.Client()));
      final resultado = await desafioService.sairDoGrupo(conviteId);

      if (mounted) {
        if (resultado != null) {
          // Mostra mensagem de sucesso
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Você saiu do grupo com sucesso!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );

          // Recarrega os grupos para atualizar a lista
          await _carregarMeusGrupos();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao sair do grupo. Tente novamente.'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Erro ao sair do grupo: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  /// Carrega os grupos da API
  Future<void> _carregarMeusGrupos() async {
    if (!mounted) return;
    
    setState(() {
      _isCarregando = true;
      _erro = null;
      _grupos = []; // Limpa a lista anterior para mostrar skeleton
    });

    try {
      final desafioService = DesafioService(http.Client(), AuthService(http.Client()));
      final resultado = await desafioService.buscarMeusGrupos();

      if (mounted) {
        setState(() {
          if (resultado != null && resultado.containsKey('grupos')) {
            final grupos = List<Map<String, dynamic>>.from(resultado['grupos']);
            _grupos = grupos.map((grupo) => _transformarGrupoParaCard(grupo)).toList();
          } else {
            _grupos = [];
          }
          _isCarregando = false;
          _lastLoadTime = DateTime.now(); // Atualiza o tempo do último carregamento
        });
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar meus grupos: $e');
      if (mounted) {
        setState(() {
          _erro = 'Erro ao carregar grupos';
          _isCarregando = false;
          _lastLoadTime = DateTime.now();
        });
      }
    }
  }

  /// Transforma dados da API para o formato do card
  Map<String, dynamic> _transformarGrupoParaCard(Map<String, dynamic> grupo) {
    final meuStatus = grupo['meu_status'] as String? ?? 'disponivel';
    final integrantes = grupo['integrantes'] as List<dynamic>? ?? [];
    final quantidadeIntegrantes = grupo['quantidade_integrantes'] as int? ?? 0;
    final tipoQuantidade = grupo['tipo_quantidade_pessoas'] as String? ?? 'Grupo_2';
    final quantidadeNecessaria = _getQuantidadeNecessaria(tipoQuantidade);

    // Determina se está completo (baseado apenas na quantidade)
    final isDone = quantidadeIntegrantes >= quantidadeNecessaria;

    // Determina cor de fundo
    final bgColor = meuStatus == 'lider'
        ? const Color(0xFFFFF3D6) // Amarelo
        : const Color(0xFFF6F6F6); // Cinza

    // Determina subtítulo
    String subtitle = '';
    if (meuStatus == 'lider') {
      // Para líder, mostra informações sobre o grupo
      if (isDone) {
        subtitle = 'Tudo pronto!';
      } else {
        subtitle = 'Aguardando completar';
      }
    } else if (meuStatus == 'membro') {
      subtitle = isDone ? 'Tudo pronto!' : 'Aguardando completar';
    } else if (meuStatus == 'solicitado') {
      subtitle = 'Aguardando aprovação';
    } else if (meuStatus == 'pendente') {
      subtitle = 'Convite pendente';
    }

    return {
      'title': grupo['desafio_nome'] as String? ?? 'Desafio',
      'subtitle': subtitle,
      'integrantes': integrantes.map((e) => e.toString()).toList(),
      'count': '$quantidadeIntegrantes/$quantidadeNecessaria',
      'bgColor': bgColor,
      'isDone': isDone,
      'type': _mapearStatusParaTipo(meuStatus),
      'convite_id': grupo['convite_id'],
      'meu_status': meuStatus,
      'desafio_id': grupo['desafio_id'],
    };
  }

  /// Mapeia o status da API para o tipo do filtro
  String _mapearStatusParaTipo(String meuStatus) {
    switch (meuStatus) {
      case 'lider':
        return 'Sou Líder';
      case 'membro':
        return 'Sou Membro';
      case 'pendente':
      case 'solicitado':
        return 'Pendentes';
      default:
        return 'Todas';
    }
  }

  /// Calcula a quantidade necessária a partir do tipo
  int _getQuantidadeNecessaria(String tipo) {
    if (tipo.startsWith('Grupo_')) {
      final numero = tipo.replaceAll('Grupo_', '');
      return int.tryParse(numero) ?? 2;
    }
    return 2;
  }

  /// Extrai as iniciais do nome completo
  String _getIniciais(String nome) {
    if (nome.isEmpty) return '';
    final partes = nome.trim().split(' ');
    if (partes.length == 1) {
      return partes[0][0].toUpperCase();
    }
    return '${partes[0][0].toUpperCase()}${partes[partes.length - 1][0].toUpperCase()}';
  }

  /// Gera uma cor única baseada nas iniciais
  Color _getCorParaIniciais(String iniciais) {
    if (iniciais.isEmpty) return const Color(0xFF2176AE);

    final cores = [
      const Color(0xFF2176AE),
      const Color(0xFFE74C3C),
      const Color(0xFF2ECC71),
      const Color(0xFFF39C12),
      const Color(0xFF9B59B6),
      const Color(0xFF1ABC9C),
      const Color(0xFFE67E22),
      const Color(0xFF3498DB),
      const Color(0xFFE91E63),
      const Color(0xFF00BCD4),
      const Color(0xFF8BC34A),
      const Color(0xFFFF9800),
      const Color(0xFF795548),
      const Color(0xFF607D8B),
      const Color(0xFF3F51B5),
      const Color(0xFF009688),
      const Color(0xFFFF5722),
      const Color(0xFF673AB7),
      const Color(0xFFCDDC39),
      const Color(0xFFFFC107),
    ];

    int hash = 0;
    for (int i = 0; i < iniciais.length; i++) {
      hash = iniciais.codeUnitAt(i) + ((hash << 5) - hash);
    }
    return cores[hash.abs() % cores.length];
  }

  List<Map<String, dynamic>> get filteredTeams {
    if (selectedTab == 0) {
      return _grupos.where((team) => team['meu_status'] != 'recusado').toList();
    }
    final tipoFiltro = tabs[selectedTab];
    return _grupos.where((team) => team['type'] == tipoFiltro).toList();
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
            // Topo original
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
            // Espaço entre topo e conteúdo
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
              color: const Color(0xFFF4F4F4),
              child: const SizedBox(
                height: 5,
              ),
            ),

            const SizedBox(height: 5),
            // Menu tipo Meus Cursos (customizado)
            Container(
              color: Colors.white,
              padding:
                  const EdgeInsets.only(left: 0, right: 0, top: 0, bottom: 0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new,
                        color: Colors.black, size: 22),
                    onPressed: () {
                      if (widget.onNavigate != null) {
                        widget.onNavigate!(4);
                      } else {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Minhas Equipas',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF333333),
                    ),
                  ),
                  Spacer(),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Conteúdo principal (filtros e cards)
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Filtros customizados
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        itemCount: tabs.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final bool selected = i == selectedTab;
                          return GestureDetector(
                            onTap: () {
                              // Apenas muda o filtro, não recarrega a API
                              setState(() => selectedTab = i);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              decoration: BoxDecoration(
                                color: selected
                                    ? const Color(0xFFFFD966)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: selected
                                      ? const Color(0xFFFFD966)
                                      : const Color(0xFFE0E0E0),
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    tabs[i],
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                      color: selected
                                          ? Colors.black
                                          : Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 18),
                    // Conteúdo: skeleton, erro ou lista
                    _isCarregando
                        ? Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Column(
                              children: List.generate(
                                5,
                                (index) => _TeamCardSkeleton(
                                  key: ValueKey('skeleton_$index'),
                                ),
                              ),
                            ),
                          )
                        : _erro != null
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(32.0),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _erro!,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          color: Colors.red,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      ElevatedButton(
                                        onPressed: _carregarMeusGrupos,
                                        child: const Text('Tentar novamente'),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : filteredTeams.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.all(24.0),
                                    child: Center(
                                      child: Text(
                                        'Nenhum grupo encontrado',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 16,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ),
                                  )
                                : Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    child: Column(
                                      children: [
                                        for (final team in filteredTeams)
                                          TeamCardV2(
                                            title: team['title'] as String,
                                            subtitle: team['subtitle'] as String,
                                            integrantes: List<String>.from(team['integrantes']),
                                            count: team['count'] as String,
                                            bgColor: team['bgColor'] as Color,
                                            isDone: team['isDone'] as bool,
                                            conviteId: team['convite_id'] as int?,
                                            meuStatus: team['meu_status'] as String,
                                            onSair: () => _sairDoGrupo(team['convite_id'] as int?),
                                            onNavigate: widget.onNavigate,
                                            getIniciais: _getIniciais,
                                            getCorParaIniciais: _getCorParaIniciais,
                                          ),
                                      ],
                                    ),
                                  ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TeamCardV2 extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<String> integrantes;
  final String count;
  final Color bgColor;
  final bool isDone;
  final int? conviteId;
  final String meuStatus;
  final VoidCallback? onSair;
  final Function(int)? onNavigate;
  final String Function(String) getIniciais;
  final Color Function(String) getCorParaIniciais;

  const TeamCardV2({
    Key? key,
    required this.title,
    required this.subtitle,
    required this.integrantes,
    required this.count,
    required this.bgColor,
    required this.isDone,
    this.conviteId,
    required this.meuStatus,
    this.onSair,
    this.onNavigate,
    required this.getIniciais,
    required this.getCorParaIniciais,
  }) : super(key: key);

  void _showExitDialog(BuildContext context) {
    final isLider = meuStatus == 'lider';
    final mensagem = isLider
        ? 'Ao sair da equipa a licença será dada ao membro mais antigo. Deseja mesmo sair?'
        : 'Deseja mesmo sair da equipa?';

    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (context) {
        return Stack(
          children: [
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(color: Colors.transparent),
              ),
            ),
            Center(
              child: Container(
                width: MediaQuery.of(context).size.width * 0.7,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'ATENÇÃO',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      mensagem,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w400,
                        fontSize: 15,
                        color: Color(0xFF888888),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                  color: Color(0xFF2176AE), width: 2),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'Voltar',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                                color: Color(0xFF2176AE),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              if (onSair != null) {
                                onSair!();
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2176AE),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 0,
                            ),
                            child: const Text(
                              'Sim',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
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
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Limita a exibição a no máximo 3 avatares
    final avataresParaExibir = integrantes.length > 3 ? 3 : integrantes.length;

    return GestureDetector(
      onTap: conviteId != null
          ? () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => SugestaoIntegracaoPage(
                    onNavigate: onNavigate,
                    conviteId: conviteId,
                    desafioTitulo: title,
                    isPushed: true,
                  ),
                ),
              );
            }
          : null,
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(22),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        margin: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w400,
                      fontSize: 13,
                      color: Color(0xFFB0B0B0),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      SizedBox(
                        width: avataresParaExibir > 0
                            ? 32 + (avataresParaExibir - 1) * 20.0
                            : 0,
                        height: 32,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: List.generate(avataresParaExibir, (i) {
                            final nome = integrantes[i];
                            final iniciais = getIniciais(nome);
                            final cor = getCorParaIniciais(iniciais);
                            return Positioned(
                              left: i * 20.0,
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.white, width: 2),
                                  shape: BoxShape.circle,
                                ),
                                child: CircleAvatar(
                                  radius: 15,
                                  backgroundColor: cor,
                                  child: Text(
                                    iniciais,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        count,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: Colors.black,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: isDone ? null : () => _showExitDialog(context),
              child: Container(
                margin: const EdgeInsets.only(left: 8),
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: isDone ? Color(0xFF43B94A) : Color(0xFFD32F2F),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    isDone ? Icons.check : Icons.close,
                    color: Colors.white,
                    size: 32,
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

/// Skeleton customizado para card de equipe
class _TeamCardSkeleton extends StatelessWidget {
  const _TeamCardSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF6F6F6), // Cor cinza padrão
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      margin: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Título
                SkeletonLoader(
                  width: double.infinity,
                  height: 17,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 4),
                // Subtítulo
                SkeletonLoader(
                  width: 150,
                  height: 13,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 10),
                // Avatares e contador
                Row(
                  children: [
                    // Stack de avatares (3 círculos)
                    SizedBox(
                      width: 32 + (2 * 20.0), // 3 avatares
                      height: 32,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: List.generate(3, (i) {
                          return Positioned(
                            left: i * 20.0,
                            child: Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.white, width: 2),
                                shape: BoxShape.circle,
                              ),
                              child: SkeletonLoader(
                                width: 30,
                                height: 30,
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Contador
                    SkeletonLoader(
                      width: 40,
                      height: 15,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Botão circular
          Container(
            margin: const EdgeInsets.only(left: 8),
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFD32F2F), // Vermelho padrão
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.close,
              color: Colors.white,
              size: 32,
            ),
          ),
        ],
      ),
    );
  }
}
