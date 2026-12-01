import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui';
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/user_greeting.dart';
import '../api/desafio_service.dart';
import 'package:http/http.dart' as http;
import '../api/auth_service.dart';

// ValueNotifier para passar dados para a página de membros do grupo
final ValueNotifier<Map<String, dynamic>?> groupMembersPageDataNotifier =
    ValueNotifier<Map<String, dynamic>?>(null);

class GroupMembersPage extends StatefulWidget {
  final Function(int)? onNavigate;
  
  const GroupMembersPage({
    Key? key,
    this.onNavigate,
  }) : super(key: key);

  @override
  State<GroupMembersPage> createState() => _GroupMembersPageState();

  /// Método estático para abrir a página com dados do grupo
  static void openWithData(String desafioNome, int? conviteId) {
    groupMembersPageDataNotifier.value = {
      'desafioNome': desafioNome,
      'conviteId': conviteId,
    };
  }
}

class _GroupMembersPageState extends State<GroupMembersPage> {
  int selectedTab = 0;
  final List<String> tabs = [
    'Todos',
    'Membros',
    'Pendentes',
  ];

  int? _conviteId;
  bool _isCarregando = false;
  String? _erro;
  List<Map<String, dynamic>> _members = [];

  @override
  void initState() {
    super.initState();
    // Escuta mudanças nos dados
    groupMembersPageDataNotifier.addListener(_onDataChanged);
    // Carrega dados iniciais se já existirem
    _loadInitialData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Sempre recarrega quando a página é aberta
    if (_conviteId != null && !_isCarregando && _members.isEmpty) {
      _carregarMembrosGrupo();
    }
  }

  @override
  void dispose() {
    groupMembersPageDataNotifier.removeListener(_onDataChanged);
    super.dispose();
  }

  void _onDataChanged() {
    _loadInitialData();
  }

  void _loadInitialData() {
    final data = groupMembersPageDataNotifier.value;
    if (data != null && mounted) {
      setState(() {
        _conviteId = data['conviteId'] as int?;
      });
      // Busca os dados da API quando tiver o conviteId
      if (_conviteId != null) {
        _carregarMembrosGrupo();
      }
    }
  }

  Future<void> _carregarMembrosGrupo() async {
    if (_conviteId == null) return;

    setState(() {
      _isCarregando = true;
      _erro = null;
      _members = [];
    });

    try {
      final desafioService = DesafioService(http.Client(), AuthService(http.Client()));
      final resultado = await desafioService.buscarMembrosGrupo(_conviteId!);

      if (mounted) {
        if (resultado != null) {
          // Extrai os dados
          final membros = resultado['membros'] as List<dynamic>? ?? [];

          // Transforma os membros para o formato esperado pela UI
          final membrosFormatados = membros.map((membro) {
            return {
              'name': membro['nome'] as String? ?? 'Desconhecido',
              'role': membro['role'] as String? ?? 'Membro',
              'status': membro['status'] as String?,
              'usuario_id': membro['usuario_id'] as int?,
              'status_membro': membro['status_membro'] as String?,
              'is_lider': membro['is_lider'] as bool? ?? false,
            };
          }).toList();

          setState(() {
            _members = membrosFormatados;
            _isCarregando = false;
          });

          debugPrint('✅ Dados carregados com sucesso');
          debugPrint('📊 Total de membros: ${_members.length}');
          debugPrint('📋 Membros: ${_members.map((m) => '${m['name']} (${m['role']})').join(', ')}');
        } else {
          setState(() {
            _erro = 'Não foi possível carregar os membros do grupo';
            _isCarregando = false;
          });
        }
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar membros: $e');
      if (mounted) {
        setState(() {
          _erro = 'Erro ao carregar dados: ${e.toString()}';
          _isCarregando = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> get filteredMembers {
    if (_isCarregando || _members.isEmpty) return [];
    if (selectedTab == 0) return _members;
    if (selectedTab == 1) {
      return _members.where((m) => m['role'] == 'Membro').toList();
    }
    return _members.where((m) => m['role'] == 'Pendente').toList();
  }

  void _mostrarBottomSheetOpcoes(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Linha cinza indicadora de arraste
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCCCCD1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            _BottomSheetItem(
              text: 'Ver Desafio',
              onTap: () {
                Navigator.pop(context);
                _verDesafio();
              },
            ),
            const Divider(height: 1, color: Color(0xFFE5E5E5)),
            _BottomSheetItem(
              text: 'Convidar membros',
              onTap: () {
                Navigator.pop(context);
                _convidarMembros();
              },
            ),
            const Divider(height: 1, color: Color(0xFFE5E5E5)),
            _BottomSheetItem(
              text: 'Iniciar Desafio',
              onTap: () {
                Navigator.pop(context);
                _iniciarDesafio();
              },
            ),
            const Divider(height: 1, color: Color(0xFFE5E5E5)),
            _BottomSheetItem(
              text: 'Sair da Equipa',
              onTap: () {
                Navigator.pop(context);
                _sairDaEquipa(context);
              },
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }

  void _verDesafio() {
    // TODO: Implementar navegação para ver detalhes do desafio
    debugPrint('Ver Desafio - conviteId: $_conviteId');
  }

  void _convidarMembros() {
    // TODO: Implementar funcionalidade de convidar membros
    debugPrint('Convidar membros - conviteId: $_conviteId');
  }

  void _iniciarDesafio() {
    // TODO: Implementar funcionalidade de iniciar desafio
    debugPrint('Iniciar Desafio - conviteId: $_conviteId');
  }

  void _sairDaEquipa(BuildContext context) {
    if (_conviteId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Erro: ID do grupo não encontrado'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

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
                width: 340,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sair da Equipa',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Tem certeza que deseja sair desta equipa? Como líder, ao sair, a equipa será dissolvida.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(
                            'Cancelar',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              color: Color(0xFF666666),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        ElevatedButton(
                          onPressed: () async {
                            Navigator.of(context).pop();
                            await _executarSairDaEquipa(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD32F2F),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Sair',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              color: Colors.white,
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

  Future<void> _executarSairDaEquipa(BuildContext context) async {
    try {
      final desafioService = DesafioService(http.Client(), AuthService(http.Client()));
      final resultado = await desafioService.sairDoGrupo(_conviteId!);

      if (resultado != null && resultado['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Você saiu da equipa com sucesso'),
              backgroundColor: Colors.green,
            ),
          );
          // Volta para Minhas Equipas
          widget.onNavigate?.call(7);
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                resultado?['message'] as String? ?? 'Erro ao sair da equipa',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Erro ao sair da equipa: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao sair da equipa. Tente novamente.'),
            backgroundColor: Colors.red,
          ),
        );
      }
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
            // Topo original igual Minhas Equipas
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
            // Saudação e pontos igual Minhas Equipas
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
            // Espaço entre topo e conteúdo igual Minhas Equipas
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Menu superior igual Minhas Equipas
                    Row(
                      children: [
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: () {
                              widget.onNavigate?.call(7); // Volta para Minhas Equipas
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(6.0),
                              child: Icon(Icons.arrow_back_ios_new,
                                  color: Colors.black, size: 22),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Sugestões de Integração',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF333333),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.more_vert, color: Colors.black),
                          onPressed: () {
                            _mostrarBottomSheetOpcoes(context);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Filtros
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
                                  if (selected)
                                    const Icon(Icons.check,
                                        size: 18, color: Colors.black),
                                  if (selected) const SizedBox(width: 6),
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
                    // Lista de membros
                    if (_isCarregando)
                      const Padding(
                        padding: EdgeInsets.all(20.0),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFFFFD966),
                          ),
                        ),
                      )
                    else if (_erro != null)
                      Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Center(
                          child: Column(
                            children: [
                              Text(
                                _erro!,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: _carregarMembrosGrupo,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFFD966),
                                ),
                                child: const Text(
                                  'Tentar novamente',
                                  style: TextStyle(color: Colors.black),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (filteredMembers.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20.0),
                        child: Center(
                          child: Text(
                            'Nenhum membro encontrado',
                            style: TextStyle(
                              color: Color(0xFFB0B0B0),
                              fontSize: 14,
                            ),
                          ),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              for (final member in filteredMembers)
                                Column(
                                  children: [
                                    _MemberRow(
                                      member: member,
                                      conviteId: _conviteId,
                                      onActionSuccess: _carregarMembrosGrupo,
                                    ),
                                    if (member != filteredMembers.last)
                                      const Divider(
                                          height: 1,
                                          thickness: 1,
                                          color: Color(0xFFE5E5E5)),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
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

class _BottomSheetItem extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const _BottomSheetItem({required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              text,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                color: Colors.black,
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFFB0B0B0)),
          ],
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  final Map<String, dynamic> member;
  final int? conviteId;
  final VoidCallback? onActionSuccess;
  
  const _MemberRow({
    required this.member,
    this.conviteId,
    this.onActionSuccess,
  });

  void _mostrarModalConfirmacao(
    BuildContext context,
    String acao,
    String nomeUsuario,
  ) {
    final bool isAceitar = acao == 'aceitar';
    final String titulo = isAceitar ? 'Aceitar Membro' : 'Remover Membro';
    final String mensagem = isAceitar
        ? 'Deseja aceitar $nomeUsuario no grupo?'
        : 'Deseja remover $nomeUsuario do grupo?';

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
                width: 340,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      mensagem,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(
                            'Cancelar',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              color: Color(0xFF666666),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        ElevatedButton(
                          onPressed: () async {
                            Navigator.of(context).pop();
                            await _executarAcao(context, acao);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isAceitar
                                ? Colors.green
                                : const Color(0xFFD32F2F),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            isAceitar ? 'Aceitar' : 'Remover',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              color: Colors.white,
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

  Future<void> _executarAcao(BuildContext context, String acao) async {
    if (conviteId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Erro: ID do grupo não encontrado'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final membroId = member['usuario_id'] as int?;
    if (membroId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Erro: ID do membro não encontrado'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      final desafioService = DesafioService(http.Client(), AuthService(http.Client()));
      
      Map<String, dynamic>? resultado;
      if (acao == 'aceitar') {
        resultado = await desafioService.aceitarMembroGrupo(
          conviteId!,
          membroId,
        );
      } else if (acao == 'remover') {
        resultado = await desafioService.removerMembroGrupo(
          conviteId!,
          membroId,
        );
      }

      if (context.mounted) {
        if (resultado != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                acao == 'aceitar'
                    ? 'Membro aceito com sucesso!'
                    : 'Membro removido com sucesso!',
              ),
              backgroundColor: Colors.green,
            ),
          );
          // Recarrega a lista para atualizar os status
          onActionSuccess?.call();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Erro ao ${acao == 'aceitar' ? 'aceitar' : 'remover'} membro. Verifique se você tem permissão.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Erro ao executar ação: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Color? actionColor;
    String? actionText;
    String? acao;
    bool isClicavel = false;
    
    switch (member['status']) {
      case 'remover':
        actionColor = Colors.red;
        actionText = 'Remover';
        acao = 'remover';
        isClicavel = true;
        break;
      case 'aceitar':
        actionColor = Colors.green;
        actionText = 'Aceitar';
        acao = 'aceitar';
        isClicavel = true;
        break;
      case 'convite':
        actionColor = const Color(0xFF2176AE);
        actionText = 'Convite enviado';
        isClicavel = false;
        break;
    }
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member['name'],
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  member['role'],
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w400,
                    fontSize: 13,
                    color: Color(0xFFB0B0B0),
                  ),
                ),
              ],
            ),
          ),
          if (actionText != null)
            isClicavel
                ? GestureDetector(
                    onTap: () {
                      _mostrarModalConfirmacao(
                        context,
                        acao!,
                        member['name'] as String,
                      );
                    },
                    child: Text(
                      actionText,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: actionColor,
                      ),
                    ),
                  )
                : Text(
                    actionText,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: actionColor,
                    ),
                  ),
        ],
      ),
    );
  }
}
