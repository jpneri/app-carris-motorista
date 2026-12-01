import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/user_greeting.dart';
import '../api/desafio_service.dart';
import '../api/auth_service.dart';
import '../services/preferences_service.dart';
import '../widgets/skeleton_loader.dart';
import 'package:http/http.dart' as http;
import 'dart:ui';
import 'dart:io';
import 'package:image_picker/image_picker.dart';

class SugestaoIntegracaoPage extends StatefulWidget {
  final Function(int)? onNavigate;
  final int? conviteId;
  final String? desafioTitulo;
  final bool isPushed;

  const SugestaoIntegracaoPage({
    Key? key,
    this.onNavigate,
    this.conviteId,
    this.desafioTitulo,
    this.isPushed = false,
  }) : super(key: key);

  @override
  State<SugestaoIntegracaoPage> createState() => _SugestaoIntegracaoPageState();
}

class _SugestaoIntegracaoPageState extends State<SugestaoIntegracaoPage> {
  int selectedTab = 0;
  final List<String> tabs = [
    'Todos',
    'Membros',
    'Pendentes',
  ];

  List<Map<String, dynamic>> _members = [];
  bool _isCarregandoMembros = false;
  String _meuStatus = 'disponivel'; // lider | membro | pendente | solicitado
  int? _meuUsuarioId;

  @override
  void initState() {
    super.initState();
    if (widget.conviteId != null) {
      _carregarMeuUsuarioId();
      _carregarMembrosGrupo();
    }
  }

  Future<void> _carregarMeuUsuarioId() async {
    try {
      final prefs = PreferencesService();
      final userInfo = await prefs.getUserInfo();
      if (userInfo != null) {
        final id = userInfo['id'];
        if (id != null) {
          setState(() {
            _meuUsuarioId = id is int ? id : int.tryParse(id.toString());
          });
        }
      }
    } catch (_) {}
  }

  Map<String, dynamic> _formatarMembro(Map<String, dynamic> membro) {
    final isLider = membro['is_lider'] as bool? ?? false;
    final statusMembro = membro['status_membro'] as String? ?? '';
    final status = membro['status'] as String?;

    String displayRole;
    if (isLider) {
      displayRole = 'Líder';
    } else if (statusMembro == 'aceito') {
      displayRole = 'Membro';
    } else if (statusMembro == 'solicitado') {
      displayRole = 'Solicitante';
    } else {
      displayRole = 'Pendente';
    }
    String actionStatus = status ?? '';
    if (actionStatus.isEmpty) {
      if (statusMembro == 'aceito') {
        actionStatus = isLider ? 'sair' : '';
      } else if (statusMembro == 'pendente') {
        actionStatus = 'convite_pendente';
      } else if (statusMembro == 'solicitado') {
        actionStatus = 'convite';
      }
    }

    return {
      'name': membro['nome'] as String? ?? 'Desconhecido',
      'role': displayRole,
      'status': actionStatus,
      'status_membro': statusMembro,
      'usuario_id': membro['usuario_id'] as int?,
      'is_lider': isLider,
    };
  }

  Future<void> _carregarMembrosGrupo() async {
    final conviteId = widget.conviteId;
    if (conviteId == null) return;

    setState(() {
      _isCarregandoMembros = true;
      _members = [];
    });

    try {
      final desafioService =
          DesafioService(http.Client(), AuthService(http.Client()));
      final resultado = await desafioService.buscarMembrosGrupo(conviteId);

      if (mounted && resultado != null) {
        final grupo = resultado['grupo'] as Map<String, dynamic>?;
        final membros = resultado['membros'] as List<dynamic>? ?? [];
        _meuStatus = grupo?['meu_status'] as String? ?? 'disponivel';

        final operadorId = grupo?['operador_id'];
        final meuId = operadorId != null
            ? (operadorId is int ? operadorId : int.tryParse(operadorId.toString()))
            : _meuUsuarioId;

        List<Map<String, dynamic>> membrosFormatados = membros
            .map((m) => _formatarMembro(m as Map<String, dynamic>))
            .toList();

        final idsNaLista = membrosFormatados
            .map((m) => m['usuario_id'] as int?)
            .whereType<int>()
            .toSet();

        if (meuId != null && !idsNaLista.contains(meuId)) {
          final prefs = PreferencesService();
          final userInfo = await prefs.getUserInfo();
          final meuNome = userInfo?['nome'] as String? ?? 'Você';

          String displayRole;
          String statusMembro;
          bool isLider;
          String actionStatus;

          switch (_meuStatus) {
            case 'lider':
              displayRole = 'Líder';
              statusMembro = 'aceito';
              isLider = true;
              actionStatus = 'sair';
              break;
            case 'membro':
              displayRole = 'Membro';
              statusMembro = 'aceito';
              isLider = false;
              actionStatus = '';
              break;
            case 'solicitado':
              displayRole = 'Solicitante';
              statusMembro = 'solicitado';
              isLider = false;
              actionStatus = 'convite';
              break;
            case 'pendente':
              displayRole = 'Pendente';
              statusMembro = 'pendente';
              isLider = false;
              actionStatus = 'convite_pendente';
              break;
            default:
              displayRole = 'Pendente';
              statusMembro = _meuStatus;
              isLider = false;
              actionStatus = '';
          }

          membrosFormatados.insert(
            0,
            {
              'name': meuNome,
              'role': displayRole,
              'status': actionStatus,
              'status_membro': statusMembro,
              'usuario_id': meuId,
              'is_lider': isLider,
            },
          );
        }

        if (meuId != null) {
          _meuUsuarioId = meuId;
        }

        setState(() {
          _members = membrosFormatados;
          _isCarregandoMembros = false;
        });
      } else if (mounted) {
        setState(() {
          _members = [];
          _isCarregandoMembros = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar membros: $e');
      if (mounted) {
        setState(() {
          _members = [];
          _isCarregandoMembros = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> get filteredMembers {
    if (selectedTab == 0) return _members;
    if (selectedTab == 1) {
      return _members.where((m) => m['role'] == 'Líder' || m['role'] == 'Membro').toList();
    }
    return _members.where((m) => m['role'] == 'Pendente' || m['role'] == 'Solicitante').toList();
  }

  Future<void> _executarSair(BuildContext context) async {
    final conviteId = widget.conviteId;
    if (conviteId == null) return;

    try {
      final resultado = await DesafioService(http.Client(), AuthService(http.Client()))
          .sairDoGrupo(conviteId);

      if (mounted) {
        if (resultado != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Você saiu da equipa'), backgroundColor: Colors.green),
          );
          if (widget.isPushed) {
            Navigator.of(context).pop();
          } else {
            widget.onNavigate?.call(7);
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Erro ao sair'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // Lista simulada de usuários para busca
  final List<Map<String, String>> allUsers = [
    {
      'name': 'Amanda Bynes',
      'avatar': 'https://randomuser.me/api/portraits/women/1.jpg'
    },
    {
      'name': 'Amanda Davies',
      'avatar': 'https://randomuser.me/api/portraits/women/2.jpg'
    },
    {
      'name': 'Amanda Oleander',
      'avatar': 'https://randomuser.me/api/portraits/women/3.jpg'
    },
    {
      'name': 'Alexandre Silva',
      'avatar': 'https://randomuser.me/api/portraits/men/1.jpg'
    },
    {
      'name': 'João Pedro',
      'avatar': 'https://randomuser.me/api/portraits/men/2.jpg'
    },
    {
      'name': 'Maria Clara',
      'avatar': 'https://randomuser.me/api/portraits/women/4.jpg'
    },
  ];

  List<Map<String, String>?> selectedUsers = List.filled(5, null);
  int? activeIndex; // Qual + está ativo para busca
  String searchQuery = '';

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
                              if (widget.isPushed) {
                                Navigator.of(context).pop();
                              } else {
                                widget.onNavigate
                                    ?.call(7); // Volta para Minhas Equipas
                              }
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon:
                              const Icon(Icons.more_vert, color: Colors.black),
                          onPressed: () {
                            showModalBottomSheet(
                              context: context,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(16)),
                              ),
                              builder: (context) {
                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      margin: const EdgeInsets.symmetric(
                                          vertical: 12),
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
                                        print('Ver Desafio');
                                      },
                                    ),
                                    const Divider(
                                        height: 1, color: Color(0xFFE5E5E5)),
                                    _BottomSheetItem(
                                      text: 'Convidar membros',
                                      onTap: () {
                                        Navigator.pop(context);
                                        showDialog(
                                          context: context,
                                          barrierDismissible: true,
                                          barrierColor:
                                              Colors.black.withOpacity(0.4),
                                          builder: (context) {
                                            return StatefulBuilder(
                                              builder:
                                                  (context, setStateDialog) {
                                                return Stack(
                                                  children: [
                                                    BackdropFilter(
                                                      filter: ImageFilter.blur(
                                                          sigmaX: 6, sigmaY: 6),
                                                      child: GestureDetector(
                                                        onTap: () =>
                                                            Navigator.of(
                                                                    context)
                                                                .pop(),
                                                        child: Container(
                                                            color: Colors
                                                                .transparent),
                                                      ),
                                                    ),
                                                    Center(
                                                      child: Container(
                                                        width: 340,
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 20,
                                                                vertical: 24),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: Colors.white,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(16),
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color: Colors
                                                                  .black
                                                                  .withOpacity(
                                                                      0.08),
                                                              blurRadius: 16,
                                                            ),
                                                          ],
                                                        ),
                                                        child: Column(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Row(
                                                              children: [
                                                                const Icon(
                                                                    Icons.edit,
                                                                    color: Color(
                                                                        0xFF2176AE)),
                                                                const SizedBox(
                                                                    width: 8),
                                                                const Expanded(
                                                                  child: Text(
                                                                    'Nova Mensagem',
                                                                    style:
                                                                        TextStyle(
                                                                      fontFamily:
                                                                          'Inter',
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700,
                                                                      fontSize:
                                                                          18,
                                                                      color: Colors
                                                                          .black,
                                                                    ),
                                                                  ),
                                                                ),
                                                                Icon(
                                                                    Icons
                                                                        .delete_outline,
                                                                    color: Color(
                                                                        0xFFCCCCCC)),
                                                              ],
                                                            ),
                                                            const SizedBox(
                                                                height: 18),
                                                            const Text(
                                                              'Para:',
                                                              style: TextStyle(
                                                                fontFamily:
                                                                    'Inter',
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                                fontSize: 15,
                                                                color: Colors
                                                                    .black,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                                height: 8),
                                                            Row(
                                                              children: [
                                                                for (int i = 0;
                                                                    i < 5;
                                                                    i++)
                                                                  Padding(
                                                                    padding: const EdgeInsets
                                                                        .only(
                                                                        right:
                                                                            8),
                                                                    child: selectedUsers[i] ==
                                                                            null
                                                                        ? GestureDetector(
                                                                            onTap:
                                                                                () async {
                                                                              final user = await showDialog<Map<String, String>>(
                                                                                context: context,
                                                                                barrierDismissible: true,
                                                                                builder: (context) {
                                                                                  TextEditingController controller = TextEditingController();
                                                                                  return StatefulBuilder(
                                                                                    builder: (context, setStateDialogSearch) {
                                                                                      final filtered = allUsers.where((u) => u['name']!.toLowerCase().contains(controller.text.toLowerCase()) && !selectedUsers.contains(u)).toList();
                                                                                      return AlertDialog(
                                                                                        title: const Text('Selecionar membro'),
                                                                                        content: Column(
                                                                                          mainAxisSize: MainAxisSize.min,
                                                                                          children: [
                                                                                            TextField(
                                                                                              controller: controller,
                                                                                              decoration: const InputDecoration(hintText: 'Buscar usuário...'),
                                                                                              onChanged: (_) => setStateDialogSearch(() {}),
                                                                                            ),
                                                                                            const SizedBox(height: 12),
                                                                                            SizedBox(
                                                                                              height: 200,
                                                                                              width: 300,
                                                                                              child: filtered.isEmpty
                                                                                                  ? const Center(child: Text('Nenhum usuário encontrado'))
                                                                                                  : ListView.builder(
                                                                                                      itemCount: filtered.length,
                                                                                                      itemBuilder: (context, idx) {
                                                                                                        final u = filtered[idx];
                                                                                                        return ListTile(
                                                                                                          leading: CircleAvatar(
                                                                                                            backgroundImage: NetworkImage(u['avatar']!),
                                                                                                          ),
                                                                                                          title: Text(u['name']!),
                                                                                                          onTap: () {
                                                                                                            Navigator.of(context).pop(u);
                                                                                                          },
                                                                                                        );
                                                                                                      },
                                                                                                    ),
                                                                                            ),
                                                                                          ],
                                                                                        ),
                                                                                      );
                                                                                    },
                                                                                  );
                                                                                },
                                                                              );
                                                                              if (user != null) {
                                                                                setState(() {
                                                                                  selectedUsers[i] = user;
                                                                                });
                                                                                setStateDialog(() {});
                                                                              }
                                                                            },
                                                                            child:
                                                                                Container(
                                                                              width: 32,
                                                                              height: 32,
                                                                              decoration: BoxDecoration(
                                                                                color: const Color(0xFFF4F4F4),
                                                                                borderRadius: BorderRadius.circular(16),
                                                                                border: Border.all(color: const Color(0xFFE5E5E5)),
                                                                              ),
                                                                              child: const Icon(Icons.add, color: Color(0xFF2176AE)),
                                                                            ),
                                                                          )
                                                                        : Stack(
                                                                            clipBehavior:
                                                                                Clip.none,
                                                                            children: [
                                                                              CircleAvatar(
                                                                                radius: 16,
                                                                                backgroundImage: NetworkImage(selectedUsers[i]!['avatar']!),
                                                                              ),
                                                                              Positioned(
                                                                                top: -6,
                                                                                right: -6,
                                                                                child: GestureDetector(
                                                                                  onTap: () {
                                                                                    setStateDialog(() {});
                                                                                    setState(() {
                                                                                      selectedUsers[i] = null;
                                                                                    });
                                                                                  },
                                                                                  child: Container(
                                                                                    width: 18,
                                                                                    height: 18,
                                                                                    decoration: BoxDecoration(
                                                                                      color: Colors.white,
                                                                                      shape: BoxShape.circle,
                                                                                      boxShadow: [
                                                                                        BoxShadow(
                                                                                          color: Colors.black.withOpacity(0.15),
                                                                                          blurRadius: 4,
                                                                                        ),
                                                                                      ],
                                                                                    ),
                                                                                    child: const Icon(Icons.close, size: 14, color: Colors.red),
                                                                                  ),
                                                                                ),
                                                                              ),
                                                                            ],
                                                                          ),
                                                                  ),
                                                              ],
                                                            ),
                                                            const SizedBox(
                                                                height: 16),
                                                            const Divider(
                                                                height: 1,
                                                                color: Color(
                                                                    0xFFE5E5E5)),
                                                            const SizedBox(
                                                                height: 16),
                                                            // Assunto separado
                                                            RichText(
                                                              text:
                                                                  const TextSpan(
                                                                style:
                                                                    TextStyle(
                                                                  fontFamily:
                                                                      'Inter',
                                                                  fontSize: 15,
                                                                  color: Colors
                                                                      .black,
                                                                ),
                                                                children: [
                                                                  TextSpan(
                                                                    text:
                                                                        'Assunto: ',
                                                                    style: TextStyle(
                                                                        fontWeight:
                                                                            FontWeight.w500),
                                                                  ),
                                                                  TextSpan(
                                                                    text:
                                                                        'Alexandre quer formar equipa consigo',
                                                                    style: TextStyle(
                                                                        fontWeight:
                                                                            FontWeight.w700),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                                height: 12),
                                                            // Texto separado por linhas, com negrito apenas nos trechos corretos
                                                            const Text(
                                                              'Alexandre convidou você para formar uma equipa\ne participar do desafio ',
                                                              style: TextStyle(
                                                                fontFamily:
                                                                    'Inter',
                                                                fontSize: 15,
                                                                color: Colors
                                                                    .black,
                                                              ),
                                                            ),
                                                            const Text.rich(
                                                              TextSpan(
                                                                children: [
                                                                  TextSpan(
                                                                    text:
                                                                        'Sugestões de Integração.',
                                                                    style: TextStyle(
                                                                        fontWeight:
                                                                            FontWeight.w700),
                                                                  ),
                                                                ],
                                                                style:
                                                                    TextStyle(
                                                                  fontFamily:
                                                                      'Inter',
                                                                  fontSize: 15,
                                                                  color: Colors
                                                                      .black,
                                                                ),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                                height: 4),
                                                            Row(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                const Text(
                                                                  'Prazo para participar: ',
                                                                  style:
                                                                      TextStyle(
                                                                    fontFamily:
                                                                        'Inter',
                                                                    fontSize:
                                                                        15,
                                                                    color: Colors
                                                                        .black,
                                                                  ),
                                                                ),
                                                                Text(
                                                                  '[Data limite]',
                                                                  style:
                                                                      const TextStyle(
                                                                    fontFamily:
                                                                        'Inter',
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    fontSize:
                                                                        15,
                                                                    color: Colors
                                                                        .black,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                            Row(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                const Text(
                                                                  'Benefícios: ',
                                                                  style:
                                                                      TextStyle(
                                                                    fontFamily:
                                                                        'Inter',
                                                                    fontSize:
                                                                        15,
                                                                    color: Colors
                                                                        .black,
                                                                  ),
                                                                ),
                                                                Text(
                                                                  '[Ganho de pontos]',
                                                                  style:
                                                                      const TextStyle(
                                                                    fontFamily:
                                                                        'Inter',
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    fontSize:
                                                                        15,
                                                                    color: Colors
                                                                        .black,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                            const SizedBox(
                                                                height: 24),
                                                            Center(
                                                              child: SizedBox(
                                                                width: double
                                                                    .infinity,
                                                                height: 48,
                                                                child:
                                                                    ElevatedButton(
                                                                  onPressed:
                                                                      selectedUsers.any((u) =>
                                                                              u !=
                                                                              null)
                                                                          ? () {
                                                                              Navigator.of(context).pop();
                                                                            }
                                                                          : null,
                                                                  style: ElevatedButton
                                                                      .styleFrom(
                                                                    backgroundColor: selectedUsers.any((u) =>
                                                                            u !=
                                                                            null)
                                                                        ? const Color(
                                                                            0xFF2176AE)
                                                                        : const Color(
                                                                            0xFFEAEAEA),
                                                                    shape:
                                                                        RoundedRectangleBorder(
                                                                      borderRadius:
                                                                          BorderRadius.circular(
                                                                              24),
                                                                    ),
                                                                    elevation:
                                                                        0,
                                                                  ),
                                                                  child:
                                                                      const Text(
                                                                    'Enviar',
                                                                    style:
                                                                        TextStyle(
                                                                      fontFamily:
                                                                          'Inter',
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                      fontSize:
                                                                          16,
                                                                      color: Colors
                                                                          .white,
                                                                    ),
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
                                              },
                                            );
                                          },
                                        );
                                      },
                                    ),
                                    const Divider(
                                        height: 1, color: Color(0xFFE5E5E5)),
                                    _BottomSheetItem(
                                      text: 'Iniciar Desafio',
                                      onTap: () {
                                        Navigator.pop(context);
                                        showModalBottomSheet(
                                          context: context,
                                          isScrollControlled: true,
                                          shape: const RoundedRectangleBorder(
                                            borderRadius: BorderRadius.vertical(
                                                top: Radius.circular(16)),
                                          ),
                                          builder: (context) {
                                            return _DesafioFormSheet();
                                          },
                                        );
                                      },
                                    ),
                                    const Divider(
                                        height: 1, color: Color(0xFFE5E5E5)),
                                    _BottomSheetItem(
                                      text: 'Sair da Equipa',
                                      onTap: () {
                                        Navigator.pop(context);
                                        showDialog(
                                          context: context,
                                          barrierDismissible: true,
                                          barrierColor:
                                              Colors.black.withOpacity(0.4),
                                          builder: (context) {
                                            return Stack(
                                              children: [
                                                BackdropFilter(
                                                  filter: ImageFilter.blur(
                                                      sigmaX: 6, sigmaY: 6),
                                                  child: GestureDetector(
                                                    onTap: () =>
                                                        Navigator.of(context)
                                                            .pop(),
                                                    child: Container(
                                                        color:
                                                            Colors.transparent),
                                                  ),
                                                ),
                                                Center(
                                                  child: Container(
                                                    width:
                                                        MediaQuery.of(context)
                                                                .size
                                                                .width *
                                                            0.7,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 24,
                                                        vertical: 28),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              20),
                                                    ),
                                                    child: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        const Text(
                                                          'ATENÇÃO',
                                                          style: TextStyle(
                                                            fontFamily: 'Inter',
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            fontSize: 20,
                                                            color: Colors.black,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            height: 12),
                                                        const Text(
                                                          'Ao sair da equipa a licença será dada ao membro mais antigo. Deseja mesmo sair?',
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: TextStyle(
                                                            fontFamily: 'Inter',
                                                            fontWeight:
                                                                FontWeight.w400,
                                                            fontSize: 15,
                                                            color: Color(
                                                                0xFF888888),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                            height: 28),
                                                        Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .spaceEvenly,
                                                          children: [
                                                            Expanded(
                                                              child:
                                                                  OutlinedButton(
                                                                onPressed: () =>
                                                                    Navigator.of(
                                                                            context)
                                                                        .pop(),
                                                                style: OutlinedButton
                                                                    .styleFrom(
                                                                  side: const BorderSide(
                                                                      color: Color(
                                                                          0xFF2176AE),
                                                                      width: 2),
                                                                  shape:
                                                                      RoundedRectangleBorder(
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                            24),
                                                                  ),
                                                                  padding: const EdgeInsets
                                                                      .symmetric(
                                                                      vertical:
                                                                          12),
                                                                ),
                                                                child:
                                                                    const Text(
                                                                  'Voltar',
                                                                  style:
                                                                      TextStyle(
                                                                    fontFamily:
                                                                        'Inter',
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    fontSize:
                                                                        16,
                                                                    color: Color(
                                                                        0xFF2176AE),
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                                width: 16),
                                                            Expanded(
                                                              child:
                                                                  ElevatedButton(
                                                                onPressed: () {
                                                                  Navigator.of(
                                                                          context)
                                                                      .pop();
                                                                  // Aqui pode executar a ação de saída
                                                                },
                                                                style: ElevatedButton
                                                                    .styleFrom(
                                                                  backgroundColor:
                                                                      const Color(
                                                                          0xFF2176AE),
                                                                  shape:
                                                                      RoundedRectangleBorder(
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                            24),
                                                                  ),
                                                                  padding: const EdgeInsets
                                                                      .symmetric(
                                                                      vertical:
                                                                          12),
                                                                  elevation: 0,
                                                                ),
                                                                child:
                                                                    const Text(
                                                                  'Sim',
                                                                  style:
                                                                      TextStyle(
                                                                    fontFamily:
                                                                        'Inter',
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    fontSize:
                                                                        16,
                                                                    color: Colors
                                                                        .white,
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
                                      },
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                );
                              },
                            );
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
                        child: _isCarregandoMembros
                            ? _MemberListSkeleton()
                            : filteredMembers.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.all(24.0),
                                    child: Center(
                                      child: Text(
                                        widget.conviteId != null
                                            ? 'Nenhum membro encontrado'
                                            : 'Nenhum membro',
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 15,
                                          color: Color(0xFF888888),
                                        ),
                                      ),
                                    ),
                                  )
                                : Column(
                                    children: [
                                      for (final member in filteredMembers)
                                        Column(
                                          children: [
                                            _MemberRow(
                                              member: member,
                                              conviteId: widget.conviteId,
                                              meuStatus: _meuStatus,
                                              meuUsuarioId: _meuUsuarioId,
                                              onRefresh: _carregarMembrosGrupo,
                                              onSair: () => _executarSair(context),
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

class _MemberListSkeleton extends StatelessWidget {
  const _MemberListSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        4,
        (index) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonLoader(
                          width: 140,
                          height: 16,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 8),
                        SkeletonLoader(
                          width: 80,
                          height: 12,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ),
                  SkeletonLoader(
                    width: 60,
                    height: 12,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
            if (index < 3)
              const Divider(
                height: 1,
                thickness: 1,
                color: Color(0xFFE5E5E5),
              ),
          ],
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  final Map<String, dynamic> member;
  final int? conviteId;
  final String meuStatus;
  final int? meuUsuarioId;
  final VoidCallback? onRefresh;
  final VoidCallback? onSair;

  const _MemberRow({
    required this.member,
    this.conviteId,
    this.meuStatus = 'disponivel',
    this.meuUsuarioId,
    this.onRefresh,
    this.onSair,
  });

  bool get _souLider => meuStatus == 'lider';
  bool get _souConvidado => meuStatus == 'pendente';
  bool get _souSolicitante => meuStatus == 'solicitado';
  bool get _souEu => (member['usuario_id'] as int?) == meuUsuarioId;

  /// Retorna (actionText, actionColor, isClicavel, acao) ou null se só visualizar
  /// acao pode ser 'aceitar_recusar' para mostrar ambos (convidado no próprio)
  (String, Color, bool, String?)? _getAcao() {
    final statusMembro = member['status_membro'] as String? ?? '';
    final isLiderMembro = member['is_lider'] as bool? ?? false;

    if (_souSolicitante) {
      return null; // Só visualiza
    }

    if (_souLider) {
      if (_souEu && isLiderMembro) {
        return ('Remover', const Color(0xFFD32F2F), true, 'sair'); // vermelho
      }
      if (statusMembro == 'pendente') {
        return ('Remover', Colors.red, true, 'remover');
      }
      if (statusMembro == 'solicitado') {
        return ('Aceitar', const Color(0xFF43A047), true, 'aceitar'); // verde
      }
      if (statusMembro == 'aceito' && !isLiderMembro) {
        return ('Remover', const Color(0xFFD32F2F), true, 'remover'); // vermelho
      }
      return null;
    }

    if (_souConvidado) {
      if (_souEu && statusMembro == 'pendente') {
        return ('aceitar_recusar', const Color(0xFF43A047), true, 'aceitar_recusar'); // verde
      }
      return null; // Para outros: só visualiza
    }

    return null;
  }

  void _executarAcao(BuildContext context, String acao) async {
    if (conviteId == null) return;

    if (acao == 'sair') {
      _mostrarDialogoSair(context);
      return;
    }

    if (acao == 'aceitar_recusar') {
      _mostrarDialogoAceitarRecusar(context);
      return;
    }

    final membroId = member['usuario_id'] as int?;
    if (membroId == null && acao != 'aceitar_convite' && acao != 'recusar') return;

    try {
      final desafioService = DesafioService(http.Client(), AuthService(http.Client()));
      Map<String, dynamic>? resultado;

      if (acao == 'aceitar') {
        resultado = await desafioService.aceitarMembroGrupo(conviteId!, membroId!);
      } else if (acao == 'remover') {
        resultado = await desafioService.removerMembroGrupo(conviteId!, membroId!);
      } else if (acao == 'aceitar_convite') {
        resultado = await desafioService.aceitarConviteGrupo(conviteId!);
      } else if (acao == 'recusar') {
        resultado = await desafioService.sairDoGrupo(conviteId!);
      }

      if (context.mounted) {
        if (resultado != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ação realizada com sucesso'), backgroundColor: Colors.green),
          );
          onRefresh?.call();
          if (acao == 'aceitar_convite' || acao == 'recusar') {
            onSair?.call();
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Erro ao executar ação'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _mostrarDialogoAceitarRecusar(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Convite pendente'),
        content: const Text('Deseja aceitar ou recusar o convite?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _executarAcao(context, 'recusar');
            },
            child: const Text('Recusar', style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _executarAcao(context, 'aceitar_convite');
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Aceitar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogoSair(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        title: const Text('Sair da equipa'),
        content: const Text(
          'Ao sair da equipa a licença será dada ao membro mais antigo. Deseja mesmo sair?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              onSair?.call();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Sim, sair', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final acao = _getAcao();
    String? actionText;
    Color? actionColor;
    bool isClicavel = false;
    String? acaoTipo;

    if (acao != null) {
      actionText = acao.$1 == 'aceitar_recusar' ? 'Aceitar' : acao.$1;
      actionColor = acao.$2;
      isClicavel = acao.$3;
      acaoTipo = acao.$4;
    } else {
      final statusMembro = member['status_membro'] as String? ?? '';
      if (statusMembro == 'solicitado') {
        actionText = 'Aguardando';
        actionColor = const Color(0xFF2176AE); // azul
      } else if (statusMembro == 'pendente' && !_souEu) {
        actionText = 'Convite Enviado';
        actionColor = const Color(0xFF2176AE); // azul
      }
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
                  member['name'] as String? ?? 'Desconhecido',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  member['role'] as String? ?? '',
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
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: isClicavel
                    ? GestureDetector(
                        onTap: () => _executarAcao(context, acaoTipo!),
                        child: Text(
                          actionText,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: actionColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      )
                    : Text(
                        actionText,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: actionColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
              ),
            ),
        ],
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

class _CustomTextField extends StatelessWidget {
  final String hintText;
  final int maxLines;
  const _CustomTextField({required this.hintText, this.maxLines = 1});

  @override
  Widget build(BuildContext context) {
    return TextField(
      maxLines: maxLines,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          color: Color(0xFFB0B0B0),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE5E5E5)),
        ),
        filled: true,
        fillColor: const Color(0xFFF9F9F9),
      ),
    );
  }
}

class _DesafioFormSheet extends StatefulWidget {
  @override
  State<_DesafioFormSheet> createState() => _DesafioFormSheetState();
}

class _DesafioFormSheetState extends State<_DesafioFormSheet> {
  final TextEditingController experienciaController = TextEditingController();
  final TextEditingController declararController = TextEditingController();
  final List<XFile> anexos = [];
  final ImagePicker _picker = ImagePicker();

  bool get isFormValid =>
      experienciaController.text.trim().isNotEmpty &&
      declararController.text.trim().isNotEmpty &&
      anexos.isNotEmpty;

  Future<void> _pickImages() async {
    final List<XFile>? picked = await _picker.pickMultiImage();
    if (picked != null && picked.isNotEmpty) {
      setState(() {
        anexos.addAll(picked);
      });
    }
  }

  void _removeAnexo(int index) {
    setState(() {
      anexos.removeAt(index);
    });
  }

  @override
  void dispose() {
    experienciaController.dispose();
    declararController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        top: 16,
        left: 20,
        right: 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFCCCCD1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text(
              'Consulta em Paragens',
              style: TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w600,
                fontSize: 18,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Qual foi sua experiência geral com o serviço?',
              style: TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w500,
                fontSize: 15,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: experienciaController,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Tell us everything.',
                hintStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  color: Color(0xFFB0B0B0),
                ),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide(color: Color(0xFFE5E5E5)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide(color: Color(0xFFE5E5E5)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide(color: Color(0xFFE5E5E5)),
                ),
                filled: true,
                fillColor: Color(0xFFF9F9F9),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Algo mais a declarar?',
              style: TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w500,
                fontSize: 15,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: declararController,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Tell us everything.',
                hintStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  color: Color(0xFFB0B0B0),
                ),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide(color: Color(0xFFE5E5E5)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide(color: Color(0xFFE5E5E5)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide(color: Color(0xFFE5E5E5)),
                ),
                filled: true,
                fillColor: Color(0xFFF9F9F9),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Envie os ficheiros solicitados',
              style: TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w500,
                fontSize: 15,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _pickImages,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 24),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9F9F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFD6D6D6),
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAEAEA),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.upload_file,
                          color: Color(0xFFB0B0B0), size: 28),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Clique aqui para fazer o upload',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        color: Color(0xFF2176AE),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (anexos.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 80,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: anexos.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, i) {
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            File(anexos[i].path),
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 2,
                          right: 2,
                          child: GestureDetector(
                            onTap: () => _removeAnexo(i),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.15),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                              child: const Icon(Icons.close,
                                  size: 18, color: Colors.red),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 28),
            Center(
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: isFormValid ? () {} : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isFormValid
                        ? const Color(0xFF2176AE)
                        : const Color(0xFFEAEAEA),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'Enviar',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color:
                          isFormValid ? Colors.white : const Color(0xFFCCCCCC),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
