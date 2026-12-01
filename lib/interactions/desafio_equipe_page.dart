import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../services/preferences_service.dart';
import '../api/api_constants.dart';
import '../api/auth_service.dart';
import '../api/desafio_service.dart';

class DesafioEquipePage extends StatefulWidget {
  final Function(int)? onNavigate;
  final String desafioId;
  final String? pontos;
  final String? valueIcon;
  final String? titulo;
  final String? subtitulo;
  final String? descricao;
  final String? imagemUrl;
  final String? instrucoes;
  final String? tipoQuantidadePessoas;
  final String? dataExpiracao;

  const DesafioEquipePage({
    super.key,
    this.onNavigate,
    required this.desafioId,
    this.pontos,
    this.valueIcon,
    this.titulo,
    this.subtitulo,
    this.descricao,
    this.imagemUrl,
    this.instrucoes,
    this.tipoQuantidadePessoas,
    this.dataExpiracao,
  });

  @override
  State<DesafioEquipePage> createState() => _DesafioEquipePageState();
}

class _DesafioEquipePageState extends State<DesafioEquipePage> {
  bool _hasTeam = false; // Simula se já tem equipe criada
  Map<int, Map<String, dynamic>> _usuariosSelecionados =
      {}; // Map<index, usuario>
  List<Map<String, dynamic>> _usuariosDisponiveis = [];
  String _nomeUsuario = 'Usuário'; // Nome do usuário logado
  StateSetter? _modalStateSetter; // Referência ao setState do modal
  bool _isEnviandoConvite = false; // Flag para controlar o estado de envio
  List<Map<String, dynamic>> _grupos = []; // Lista de grupos do desafio
  bool _isCarregandoGrupos =
      false; // Flag para controlar o carregamento dos grupos
  bool _mostrarEquipes = false; // Flag para mostrar/ocultar seção de equipes
  final ScrollController _scrollController =
      ScrollController(); // Controller para scroll
  bool _isEnviandoSolicitacao =
      false; // Flag para controlar o envio de solicitação
  Map<String, dynamic>?
      _grupoAtualizado; // Armazena o grupo com status atualizado

  @override
  void initState() {
    super.initState();
    _carregarUsuarios();
    _carregarNomeUsuario();
    _buscarGrupos(); // Carrega as equipes automaticamente ao abrir a página
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// Carrega o nome do usuário logado
  Future<void> _carregarNomeUsuario() async {
    try {
      final preferencesService = PreferencesService();
      final userInfo = await preferencesService.getUserInfo();

      if (userInfo != null) {
        final nome = userInfo['nome'] as String?;
        if (nome != null && nome.isNotEmpty) {
          // Pega apenas o primeiro nome (antes do espaço, se houver)
          final primeiroNome = nome.split(' ').first;
          setState(() {
            _nomeUsuario = primeiroNome;
          });
        }
      }
    } catch (e) {
      debugPrint('Erro ao obter nome do usuário: $e');
    }
  }

  /// Carrega a lista de usuários da API
  Future<void> _carregarUsuarios() async {
    try {
      debugPrint('🔍 Tentando carregar usuários da API...');

      // Obter o token de autenticação
      final authService = AuthService(http.Client());
      final token = await authService.getSavedToken();

      if (token == null) {
        debugPrint('❌ Token não encontrado');
        setState(() {
          _usuariosDisponiveis = [];
        });
        return;
      }

      // Fazer requisição para a API
      final client = http.Client();
      final response = await client.get(
        Uri.parse(ApiConstants.usuariosEndpoint),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      debugPrint('📡 Status Code: ${response.statusCode}');
      debugPrint('📥 Resposta: ${response.body}');

      if (response.statusCode == 200) {
        final dynamic jsonData = json.decode(response.body);
        debugPrint('✅ Tipo do JSON decodificado: ${jsonData.runtimeType}');

        List<Map<String, dynamic>> usuarios = [];

        // Verifica se a resposta é um objeto com 'data' ou 'usuarios'
        if (jsonData is Map) {
          if (jsonData.containsKey('data')) {
            final data = jsonData['data'];
            if (data is List) {
              usuarios = List<Map<String, dynamic>>.from(data);
            } else if (data is Map && data.containsKey('usuarios')) {
              usuarios = List<Map<String, dynamic>>.from(data['usuarios']);
            }
          } else if (jsonData.containsKey('usuarios')) {
            usuarios = List<Map<String, dynamic>>.from(jsonData['usuarios']);
          }
        } else if (jsonData is List) {
          usuarios = List<Map<String, dynamic>>.from(jsonData);
        }

        debugPrint('✅ ${usuarios.length} usuários carregados');
        if (usuarios.isNotEmpty) {
          debugPrint('✅ Primeiro usuário: ${usuarios[0]}');
        }

        setState(() {
          _usuariosDisponiveis = usuarios;
        });
        debugPrint(
          '✅ Lista de usuários atualizada: ${_usuariosDisponiveis.length}',
        );
      } else {
        debugPrint('❌ Erro na API: Status ${response.statusCode}');
        debugPrint('❌ Resposta: ${response.body}');
        setState(() {
          _usuariosDisponiveis = [];
        });
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Erro ao carregar usuários: $e');
      debugPrint('❌ Stack trace: $stackTrace');
      // Em caso de erro, inicializa com lista vazia
      setState(() {
        _usuariosDisponiveis = [];
      });
    }
  }

  /// Extrai o número máximo de pessoas do tipo
  int _getMaxPessoas() {
    final tipo = widget.tipoQuantidadePessoas ?? 'Individual';
    if (tipo == 'Individual') return 1;
    if (tipo.startsWith('Grupo_')) {
      final numero = tipo.replaceAll('Grupo_', '');
      return int.tryParse(numero) ?? 2;
    }
    return 2; // Default
  }

  /// Extrai as iniciais do nome completo (primeira letra do nome + primeira letra do sobrenome)
  String _getIniciais(String nome) {
    if (nome.isEmpty) return '';
    final partes = nome.trim().split(' ');
    if (partes.length == 1) {
      // Se só tem um nome, retorna apenas a primeira letra
      return partes[0][0].toUpperCase();
    }
    // Retorna primeira letra do primeiro nome + primeira letra do último nome
    return '${partes[0][0].toUpperCase()}${partes[partes.length - 1][0].toUpperCase()}';
  }

  /// Gera uma cor única baseada nas iniciais
  Color _getCorParaIniciais(String iniciais) {
    if (iniciais.isEmpty) return const Color(0xFF2176AE);

    // Paleta de cores vibrantes e distintas
    final cores = [
      const Color(0xFF2176AE), // Azul original
      const Color(0xFFE74C3C), // Vermelho
      const Color(0xFF2ECC71), // Verde
      const Color(0xFFF39C12), // Laranja
      const Color(0xFF9B59B6), // Roxo
      const Color(0xFF1ABC9C), // Turquesa
      const Color(0xFFE67E22), // Laranja escuro
      const Color(0xFF3498DB), // Azul claro
      const Color(0xFFE91E63), // Rosa
      const Color(0xFF00BCD4), // Ciano
      const Color(0xFF8BC34A), // Verde claro
      const Color(0xFFFF9800), // Laranja vibrante
      const Color(0xFF795548), // Marrom
      const Color(0xFF607D8B), // Azul acinzentado
      const Color(0xFF3F51B5), // Índigo
      const Color(0xFF009688), // Verde-azulado
      const Color(0xFFFF5722), // Vermelho escuro
      const Color(0xFF673AB7), // Roxo escuro
      const Color(0xFFCDDC39), // Lima
      const Color(0xFFFFC107), // Âmbar
    ];

    // Usa um hash simples das iniciais para selecionar uma cor
    int hash = 0;
    for (int i = 0; i < iniciais.length; i++) {
      hash = iniciais.codeUnitAt(i) + ((hash << 5) - hash);
    }

    // Garante que o índice seja positivo e dentro do range
    final indice = hash.abs() % cores.length;
    return cores[indice];
  }

  /// Abre a janela de pesquisa de usuários
  void _abrirPesquisaUsuario(int index) {
    debugPrint(
      '🔍 Abrindo pesquisa de usuário. Total disponível: ${_usuariosDisponiveis.length}',
    );
    if (_usuariosDisponiveis.isEmpty) {
      debugPrint('⚠️ Lista vazia! Tentando recarregar...');
      _carregarUsuarios().then((_) {
        if (mounted) {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (context) => _buildPesquisaUsuarioBottomSheet(index),
          );
        }
      });
    } else {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => _buildPesquisaUsuarioBottomSheet(index),
      );
    }
  }

  /// Remove um usuário selecionado
  void _removerUsuario(int index) {
    setState(() {
      _usuariosSelecionados.remove(index);
    });
    // Atualiza o bottom sheet principal se ainda estiver aberto
    if (_modalStateSetter != null) {
      _modalStateSetter!(() {
        // Força rebuild do bottom sheet para atualizar o botão
      });
    }
  }

  /// Verifica se pode enviar convites
  /// Agora permite enviar com pelo menos 1 pessoa selecionada
  bool _podeEnviarConvite() {
    // Verifica se há pelo menos 1 usuário selecionado com ID válido
    final temUsuarioValido = _usuariosSelecionados.values.any(
      (usuario) => usuario['id'] != null,
    );

    return temUsuarioValido && !_isEnviandoConvite;
  }

  /// Obtém os IDs dos usuários selecionados
  List<int> _obterIdsConvidados() {
    return _usuariosSelecionados.values
        .where((usuario) => usuario['id'] != null)
        .map((usuario) {
          final id = usuario['id'];
          if (id is int) return id;
          if (id is String) return int.tryParse(id) ?? 0;
          return int.tryParse(id.toString()) ?? 0;
        })
        .where((id) => id > 0)
        .toList();
  }

  /// Busca os grupos do desafio
  Future<void> _buscarGrupos() async {
    if (_isCarregandoGrupos) return;

    setState(() {
      _isCarregandoGrupos = true;
    });

    try {
      final desafioId = int.tryParse(widget.desafioId);
      if (desafioId == null) {
        debugPrint('❌ ID do desafio inválido: ${widget.desafioId}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro: ID do desafio inválido'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final desafioService =
          DesafioService(http.Client(), AuthService(http.Client()));
      final resultado = await desafioService.buscarGruposDesafio(desafioId);

      if (mounted) {
        setState(() {
          if (resultado != null && resultado.containsKey('grupos')) {
            _grupos = List<Map<String, dynamic>>.from(resultado['grupos']);
            _mostrarEquipes = true;
          } else {
            _grupos = [];
            _mostrarEquipes = true;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Nenhum grupo encontrado para este desafio'),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 2),
              ),
            );
          }
        });

        // Faz scroll até o final após os grupos serem carregados
        if (_mostrarEquipes) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
              );
            }
          });
        }
      }
    } catch (e) {
      debugPrint('❌ Erro ao buscar grupos: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao buscar grupos: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCarregandoGrupos = false;
        });
      }
    }
  }

  /// Envia os convites para o desafio em grupo
  Future<void> _enviarConvites() async {
    if (!_podeEnviarConvite()) return;

    setState(() {
      _isEnviandoConvite = true;
    });

    try {
      final desafioId = int.tryParse(widget.desafioId);
      if (desafioId == null) {
        debugPrint('❌ ID do desafio inválido: ${widget.desafioId}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro: ID do desafio inválido'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final convidados = _obterIdsConvidados();
      if (convidados.isEmpty) {
        debugPrint('❌ Nenhum convidado válido selecionado');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Por favor, selecione pelo menos um usuário'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final desafioService =
          DesafioService(http.Client(), AuthService(http.Client()));
      final resultado = await desafioService.enviarConviteDesafioGrupo(
        desafioId,
        convidados,
      );

      if (mounted) {
        if (resultado != null) {
          // Sucesso - fecha o modal
          Navigator.of(context).pop();

          // Mostra mensagem de sucesso
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Convites enviados com sucesso!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        } else {
          // Erro
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao enviar convites. Tente novamente.'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Erro ao enviar convites: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isEnviandoConvite = false;
        });
      }
    }
  }

  /// Formata a data de expiração para o formato brasileiro
  String _formatDataExpiracao() {
    if (widget.dataExpiracao == null || widget.dataExpiracao!.isEmpty) {
      return '[Data limite]';
    }

    try {
      // Tenta parsear a data no formato ISO (YYYY-MM-DD)
      final date = DateTime.parse(widget.dataExpiracao!);
      // Formata para o formato brasileiro (dd/MM/yyyy)
      final day = date.day.toString().padLeft(2, '0');
      final month = date.month.toString().padLeft(2, '0');
      final year = date.year.toString();
      return '$day/$month/$year';
    } catch (e) {
      // Se não conseguir parsear, retorna o valor original ou placeholder
      return widget.dataExpiracao ?? '[Data limite]';
    }
  }

  /// Constrói um card de equipe
  Widget _buildEquipeCard(Map<String, dynamic> grupo) {
    final integrantes = grupo['integrantes'] as List<dynamic>? ?? [];
    final vagasDisponiveis = grupo['vagas_disponiveis'] as int? ?? 0;
    final liderNome = grupo['lider_nome'] as String? ?? 'Desconhecido';
    final meuStatus = grupo['meu_status'] as String? ?? 'disponivel';
    final souLider = grupo['sou_lider'] as bool? ?? (meuStatus == 'lider');
    final totalMembros = grupo['quantidade_integrantes'] as int? ?? 0;
    final quantidadeNecessaria = grupo['quantidade_necessaria'] as int? ?? 0;
    final isLider = souLider;
    final podeClicar = !isLider; // Só pode clicar se não for líder

    // Limita a exibição a no máximo 3 avatares
    final avataresParaExibir = integrantes.length > 3 ? 3 : integrantes.length;
    // Calcula a largura correta: (número de avatares - 1) * espaçamento + largura do avatar
    // Cada avatar tem 40px e está espaçado 28px do anterior
    final larguraStack =
        avataresParaExibir > 0 ? ((avataresParaExibir - 1) * 28.0) + 40.0 : 0.0;

    return GestureDetector(
      onTap: podeClicar ? () => _mostrarBottomSheetSolicitacao(grupo) : null,
      child: Container(
        width: 280,
        margin: const EdgeInsets.only(right: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F4F4),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatares dos integrantes
            Row(
              children: [
                // Avatares sobrepostos
                SizedBox(
                  width: larguraStack > 0 ? larguraStack : 40,
                  height: 40,
                  child: Stack(
                    clipBehavior: Clip
                        .none, // Permite que os avatares saiam do Stack se necessário
                    children: List.generate(
                      avataresParaExibir,
                      (index) {
                        final nome = integrantes[index].toString();
                        final iniciais = _getIniciais(nome);
                        final cor = _getCorParaIniciais(iniciais);
                        return Positioned(
                          left: index * 28.0,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: cor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                iniciais,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Inter',
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Vagas disponíveis (se houver)
                if (vagasDisponiveis > 0)
                  Expanded(
                    child: Text(
                      '$vagasDisponiveis vagas',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF222222),
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // Líder
            Text(
              souLider ? 'Líder: Você' : 'Líder: $liderNome',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF222222),
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 8),
            // Total de membros
            Row(
              children: [
                const Icon(
                  Icons.person,
                  size: 16,
                  color: Color(0xFF2176AE),
                ),
                const SizedBox(width: 4),
                Text(
                  '$totalMembros/$quantidadeNecessaria',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF888888),
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Mostra o bottom sheet de solicitação de entrada
  void _mostrarBottomSheetSolicitacao(Map<String, dynamic> grupo) async {
    // Busca o status atualizado do grupo antes de abrir
    await _atualizarStatusGrupo(grupo);

    // Cria uma cópia do grupo para poder modificar sem afetar o original
    final grupoLocal = Map<String, dynamic>.from(_grupoAtualizado ?? grupo);

    if (mounted) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return _buildSolicitacaoBottomSheet(
              grupoLocal,
              setModalState,
            );
          },
        ),
      );
    }
  }

  /// Atualiza o status do grupo buscando os dados mais recentes
  Future<void> _atualizarStatusGrupo(Map<String, dynamic> grupo) async {
    try {
      final desafioId = int.tryParse(widget.desafioId);
      if (desafioId == null) {
        _grupoAtualizado = grupo;
        return;
      }

      final desafioService =
          DesafioService(http.Client(), AuthService(http.Client()));
      final resultado = await desafioService.buscarGruposDesafio(desafioId);

      if (resultado != null && resultado.containsKey('grupos')) {
        final grupos = List<Map<String, dynamic>>.from(resultado['grupos']);
        final conviteId = grupo['convite_id'] as int?;

        if (conviteId != null) {
          // Encontra o grupo correspondente pelo convite_id
          try {
            final grupoEncontrado = grupos.firstWhere(
              (g) => g['convite_id'] == conviteId,
            );
            _grupoAtualizado = grupoEncontrado;
          } catch (e) {
            // Se não encontrar, usa o grupo original
            _grupoAtualizado = grupo;
          }
        } else {
          _grupoAtualizado = grupo;
        }
      } else {
        _grupoAtualizado = grupo;
      }
    } catch (e) {
      debugPrint('❌ Erro ao atualizar status do grupo: $e');
      _grupoAtualizado = grupo;
    }
  }

  /// Constrói o bottom sheet de solicitação
  Widget _buildSolicitacaoBottomSheet(
    Map<String, dynamic> grupo,
    StateSetter setModalState,
  ) {
    final integrantes = grupo['integrantes'] as List<dynamic>? ?? [];
    final vagasDisponiveis = grupo['vagas_disponiveis'] as int? ?? 0;
    final liderNome = grupo['lider_nome'] as String? ?? 'Desconhecido';
    final meuStatus = grupo['meu_status'] as String? ?? 'disponivel';
    final conviteId = grupo['convite_id'] as int?;
    final desafioNome =
        grupo['desafio_nome'] as String? ?? widget.titulo ?? 'Desafio';
    // Tenta buscar a descrição de vários campos possíveis
    final desafioDescricao = grupo['desafio_descricao'] as String? ??
        grupo['desafio_subtitulo'] as String? ??
        grupo['descricao'] as String? ??
        widget.descricao ??
        widget.subtitulo ??
        '';

    // Debug para verificar o que está vindo
    debugPrint('🔍 Dados do grupo para descrição:');
    debugPrint('   desafio_descricao: ${grupo['desafio_descricao']}');
    debugPrint('   desafio_subtitulo: ${grupo['desafio_subtitulo']}');
    debugPrint('   descricao: ${grupo['descricao']}');
    debugPrint('   widget.descricao: ${widget.descricao}');
    debugPrint('   widget.subtitulo: ${widget.subtitulo}');
    debugPrint('   desafioDescricao final: $desafioDescricao');

    // Determina o texto e estado do botão
    final isMembro = meuStatus == 'membro' || meuStatus == 'pendente';
    final jaSolicitou = meuStatus == 'solicitado';
    final podeEnviar = !isMembro && !jaSolicitou && !_isEnviandoSolicitacao;

    String textoBotao = 'Enviar pedido';
    if (isMembro) {
      textoBotao = 'Pedido Enviado';
    } else if (jaSolicitou) {
      textoBotao = 'Pedido Já enviado';
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Indicador de arrastar (linha cinza no topo)
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 8),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCCCCCC),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Objetivo: $desafioNome',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF222222),
                        fontFamily: 'Inter',
                      ),
                    ),
                    // Descrição logo após o título
                    const SizedBox(height: 8),
                    Text(
                      desafioDescricao.isNotEmpty
                          ? desafioDescricao
                          : (widget.descricao ?? widget.subtitulo ?? ''),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF888888),
                        fontFamily: 'Inter',
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              // Seção Líder e Participantes lado a lado
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Seção Líder - menos espaço
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Líder',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF222222),
                              fontFamily: 'Inter',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color:
                                  _getCorParaIniciais(_getIniciais(liderNome)),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                _getIniciais(liderNome),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Inter',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Seção Participantes - mais espaço
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Participantes',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF222222),
                              fontFamily: 'Inter',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              // Avatares sobrepostos
                              SizedBox(
                                width: integrantes.length > 0
                                    ? ((integrantes.length > 3
                                                ? 3
                                                : integrantes.length - 1) *
                                            28.0) +
                                        50.0
                                    : 0,
                                height: 50,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: List.generate(
                                    integrantes.length > 3
                                        ? 3
                                        : integrantes.length,
                                    (index) {
                                      final nome =
                                          integrantes[index].toString();
                                      final iniciais = _getIniciais(nome);
                                      final cor = _getCorParaIniciais(iniciais);
                                      return Positioned(
                                        left: index * 28.0,
                                        child: Container(
                                          width: 50,
                                          height: 50,
                                          decoration: BoxDecoration(
                                            color: cor,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 2,
                                            ),
                                          ),
                                          child: Center(
                                            child: Text(
                                              iniciais,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                fontFamily: 'Inter',
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Vagas disponíveis
                              if (vagasDisponiveis > 0)
                                Flexible(
                                  child: Text(
                                    '+ $vagasDisponiveis vagas disponíveis',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w400,
                                      color: Color(0xFF888888),
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Botão
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: podeEnviar
                        ? () =>
                            _enviarSolicitacao(conviteId, grupo, setModalState)
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          podeEnviar ? Colors.black : const Color(0xFFE5E5E5),
                      disabledBackgroundColor: const Color(0xFFE5E5E5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      elevation: 0,
                    ),
                    child: _isEnviandoSolicitacao
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(
                            textoBotao,
                            style: TextStyle(
                              color: podeEnviar
                                  ? Colors.white
                                  : const Color(0xFF999999),
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Inter',
                              letterSpacing: 0.2,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Envia solicitação de entrada no grupo
  Future<void> _enviarSolicitacao(
    int? conviteId,
    Map<String, dynamic> grupo,
    StateSetter setModalState,
  ) async {
    if (conviteId == null || _isEnviandoSolicitacao) return;

    setState(() {
      _isEnviandoSolicitacao = true;
    });

    try {
      final desafioService =
          DesafioService(http.Client(), AuthService(http.Client()));
      final resultado = await desafioService.solicitarEntradaGrupo(conviteId);

      if (mounted) {
        if (resultado != null) {
          // Atualiza o estado do grupo localmente para "solicitado"
          grupo['meu_status'] = 'solicitado';
          if (_grupoAtualizado != null) {
            _grupoAtualizado!['meu_status'] = 'solicitado';
          }

          // Atualiza o bottom sheet para mostrar "Pedido enviado"
          setModalState(() {});

          // Mostra mensagem de sucesso
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pedido enviado com sucesso!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );

          // Recarrega os grupos em background para atualizar a lista
          _buscarGrupos();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao enviar pedido. Tente novamente.'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Erro ao enviar solicitação: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isEnviandoSolicitacao = false;
        });
        // Atualiza o bottom sheet novamente para remover o loading e atualizar o botão
        setModalState(() {});
      }
    }
  }

  /// Mostra o bottom sheet de nova mensagem
  void _showNovaMensagemModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setModalState) {
          // Armazena a referência ao setState do modal para poder atualizá-lo depois
          _modalStateSetter = setModalState;
          return _buildNovaMensagemBottomSheet();
        },
      ),
    ).then((_) {
      // Limpa a referência quando o bottom sheet fecha
      _modalStateSetter = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.white,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Header com botão voltar e pontos
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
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
                  if (widget.pontos != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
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
                            widget.valueIcon ?? 'assets/images/estela.png',
                            width: 20,
                            height: 20,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            widget.pontos!,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: Color(0xFF222222),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const SizedBox(width: 40),
                ],
              ),
            ),
            // Conteúdo principal
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 16),
                    // Imagem do desafio
                    Container(
                      width: double.infinity,
                      height: 200,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F0F0),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: widget.imagemUrl != null &&
                              widget.imagemUrl!.isNotEmpty
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.network(
                                widget.imagemUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return const Center(
                                    child: Icon(
                                      Icons.image,
                                      size: 48,
                                      color: Color(0xFFCCCCCC),
                                    ),
                                  );
                                },
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                },
                              ),
                            )
                          : const Center(
                              child: Icon(
                                Icons.image,
                                size: 48,
                                color: Color(0xFFCCCCCC),
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    // Tag "DESAFIO EM EQUIPA"
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'DESAFIO EM EQUIPA',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          fontFamily: 'Inter',
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Título
                    Text(
                      widget.titulo ?? 'Desafio em Equipa',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF222222),
                        fontFamily: 'Inter',
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Seção Descrição
                    const Text(
                      'Descrição',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF222222),
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.descricao ??
                          widget.subtitulo ??
                          'Descrição do desafio em equipe.',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF888888),
                        height: 1.5,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Seção Instruções
                    const Text(
                      'Instruções',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF222222),
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.instrucoes ?? 'Instruções do desafio em equipe.',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF888888),
                        height: 1.5,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Seção Equipes
                    if (_mostrarEquipes) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Equipes',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF222222),
                              fontFamily: 'Inter',
                            ),
                          ),
                          if (_grupos.length > 2)
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_forward_ios,
                                size: 16,
                                color: Color(0xFF222222),
                              ),
                              onPressed: () {
                                // TODO: Navegar para tela completa de equipes
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_grupos.isEmpty)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Text(
                              'Nenhuma equipe encontrada',
                              style: TextStyle(
                                fontSize: 16,
                                color: Color(0xFF888888),
                                fontFamily: 'Inter',
                              ),
                            ),
                          ),
                        )
                      else
                        SizedBox(
                          height: 140,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _grupos.length,
                            itemBuilder: (context, index) {
                              return _buildEquipeCard(_grupos[index]);
                            },
                          ),
                        ),
                      const SizedBox(height: 24),
                    ] else if (!_hasTeam)
                      Center(
                        child: RichText(
                          textAlign: TextAlign.center,
                          text: TextSpan(
                            style: const TextStyle(
                              fontSize: 16,
                              color: Color(0xFF888888),
                              fontFamily: 'Inter',
                            ),
                            children: [
                              const TextSpan(text: 'Nenhuma equipe criada. '),
                              WidgetSpan(
                                child: GestureDetector(
                                  onTap: _showNovaMensagemModal,
                                  child: const Text(
                                    'Seja o primeiro!',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Color(0xFF2176AE),
                                      decoration: TextDecoration.underline,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
            // Botões no rodapé
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _showNovaMensagemModal,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: Color(0xFF2176AE),
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text(
                        'Formar Equipa',
                        style: TextStyle(
                          color: Color(0xFF2176AE),
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isCarregandoGrupos ? null : _buscarGrupos,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        elevation: 0,
                      ),
                      child: _isCarregandoGrupos
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Text(
                              'Iniciar',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Inter',
                              ),
                            ),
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

  Widget _buildNovaMensagemBottomSheet() {
    final maxPessoas = _getMaxPessoas();

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header do bottom sheet
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Image.asset(
                            'assets/images/novamensagem.png',
                            width: 25,
                            height: 25,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Nova Mensagem',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF222222),
                                fontFamily: 'Inter',
                                letterSpacing: -0.3,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Image.asset(
                          'assets/images/lixinho.png',
                          width: 20,
                          height: 20,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Seção "Para:"
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Text(
                      'Para:',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF222222),
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Círculos vazados com borda azul e + azul ou inicial do nome (com scroll horizontal se necessário)
                    Flexible(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(
                            maxPessoas,
                            (index) => GestureDetector(
                              onTap: () {
                                if (_usuariosSelecionados.containsKey(index)) {
                                  _removerUsuario(index);
                                } else {
                                  _abrirPesquisaUsuario(index);
                                }
                              },
                              child: Container(
                                margin: const EdgeInsets.only(right: 20),
                                width: 45,
                                height: 45,
                                child: _usuariosSelecionados
                                            .containsKey(index) &&
                                        _usuariosSelecionados[index] != null &&
                                        _usuariosSelecionados[index]!['nome'] !=
                                            null &&
                                        _usuariosSelecionados[index]!['nome']
                                            .toString()
                                            .isNotEmpty
                                    ? Container(
                                        width: 45,
                                        height: 45,
                                        decoration: BoxDecoration(
                                          color: _getCorParaIniciais(
                                            _getIniciais(
                                              _usuariosSelecionados[index]![
                                                      'nome']
                                                  .toString(),
                                            ),
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child: Text(
                                            _getIniciais(
                                              _usuariosSelecionados[index]![
                                                      'nome']
                                                  .toString(),
                                            ),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              fontFamily: 'Inter',
                                            ),
                                          ),
                                        ),
                                      )
                                    : Image.asset(
                                        'assets/images/adduserplus.png',
                                        width: 45,
                                        height: 45,
                                        fit: BoxFit.contain,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Assunto
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF222222),
                      fontFamily: 'Inter',
                      height: 1.4,
                    ),
                    children: [
                      const TextSpan(
                        text: 'Assunto: ',
                        style: TextStyle(fontWeight: FontWeight.w400),
                      ),
                      TextSpan(
                        text: '$_nomeUsuario quer formar equipa consigo',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
              // Corpo da mensagem
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 16,
                          color: Color(0xFF222222),
                          height: 1.5,
                          fontFamily: 'Inter',
                        ),
                        children: [
                          TextSpan(
                            text:
                                '$_nomeUsuario convidou você para formar uma equipa e participar do desafio ',
                            style: const TextStyle(fontWeight: FontWeight.w400),
                          ),
                          TextSpan(
                            text: widget.titulo ?? 'Sugestões de Integração',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const TextSpan(
                            text: '.',
                            style: TextStyle(fontWeight: FontWeight.w400),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Prazo para participar: ${_formatDataExpiracao()}',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF222222),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w400,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Benefícios: ${widget.pontos ?? "+120"}',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF222222),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w400,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              // Botão Enviar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _podeEnviarConvite() ? _enviarConvites : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _podeEnviarConvite()
                          ? const Color(0xFF2176AE)
                          : const Color(0xFFE5E5E5),
                      disabledBackgroundColor: const Color(0xFFE5E5E5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      elevation: 0,
                    ),
                    child: _isEnviandoConvite
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(
                            'Enviar',
                            style: TextStyle(
                              color: _podeEnviarConvite()
                                  ? Colors.white
                                  : const Color(0xFF999999),
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Inter',
                              letterSpacing: 0.2,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPesquisaUsuarioBottomSheet(int index) {
    debugPrint(
      '🔍 Abrindo bottom sheet com ${_usuariosDisponiveis.length} usuários disponíveis',
    );
    return _PesquisaUsuarioBottomSheet(
      usuariosDisponiveis: _usuariosDisponiveis,
      onUsuarioSelecionado: (usuario) {
        debugPrint('═══════════════════════════════════════');
        debugPrint('🔍 CALLBACK RECEBIDO');
        debugPrint('═══════════════════════════════════════');
        debugPrint('🔍 Usuário recebido: $usuario');
        debugPrint('🔍 Índice: $index');
        debugPrint('🔍 Estado antes: $_usuariosSelecionados');

        // Fecha o bottom sheet de pesquisa primeiro
        Navigator.of(context).pop();
        debugPrint('✅ Bottom sheet de pesquisa fechado');

        // Atualiza o estado do widget pai
        setState(() {
          _usuariosSelecionados[index] = usuario;
          debugPrint('✅ Estado atualizado no setState');
          debugPrint('✅ Estado depois: $_usuariosSelecionados');
          debugPrint(
              '✅ Slots preenchidos: ${_usuariosSelecionados.length}/${_getMaxPessoas()}');
          debugPrint('✅ Pode enviar: ${_podeEnviarConvite()}');
        });

        // Atualiza o bottom sheet principal se ainda estiver aberto
        if (_modalStateSetter != null) {
          _modalStateSetter!(() {
            // Força rebuild do bottom sheet para atualizar o botão
            debugPrint('✅ Bottom sheet principal atualizado');
          });
        }

        debugPrint('═══════════════════════════════════════');
      },
    );
  }
}

class _PesquisaUsuarioBottomSheet extends StatefulWidget {
  final List<Map<String, dynamic>> usuariosDisponiveis;
  final Function(Map<String, dynamic>) onUsuarioSelecionado;

  const _PesquisaUsuarioBottomSheet({
    required this.usuariosDisponiveis,
    required this.onUsuarioSelecionado,
  });

  @override
  State<_PesquisaUsuarioBottomSheet> createState() =>
      _PesquisaUsuarioBottomSheetState();
}

class _PesquisaUsuarioBottomSheetState
    extends State<_PesquisaUsuarioBottomSheet> {
  List<Map<String, dynamic>> usuariosFiltrados = [];

  @override
  void initState() {
    super.initState();
    // Inicia com todos os usuários visíveis - usa a lista original diretamente
    usuariosFiltrados = List.from(widget.usuariosDisponiveis);
    debugPrint(
      '🔍 BottomSheet iniciado com ${usuariosFiltrados.length} usuários',
    );
    debugPrint(
      '🔍 Total de usuários disponíveis: ${widget.usuariosDisponiveis.length}',
    );
    if (widget.usuariosDisponiveis.isEmpty) {
      debugPrint('⚠️ AVISO: Lista de usuários está vazia!');
    } else {
      debugPrint('✅ Primeiro usuário: ${widget.usuariosDisponiveis[0]}');
      debugPrint(
          '✅ Primeiro usuário nome: ${widget.usuariosDisponiveis[0]['nome']}');
    }
  }

  /// Extrai as iniciais do nome completo (primeira letra do nome + primeira letra do sobrenome)
  String _getIniciais(String nome) {
    if (nome.isEmpty) return '';
    final partes = nome.trim().split(' ');
    if (partes.length == 1) {
      // Se só tem um nome, retorna apenas a primeira letra
      return partes[0][0].toUpperCase();
    }
    // Retorna primeira letra do primeiro nome + primeira letra do último nome
    return '${partes[0][0].toUpperCase()}${partes[partes.length - 1][0].toUpperCase()}';
  }

  /// Gera uma cor única baseada nas iniciais
  Color _getCorParaIniciais(String iniciais) {
    if (iniciais.isEmpty) return const Color(0xFF2176AE);

    // Paleta de cores vibrantes e distintas
    final cores = [
      const Color(0xFF2176AE), // Azul original
      const Color(0xFFE74C3C), // Vermelho
      const Color(0xFF2ECC71), // Verde
      const Color(0xFFF39C12), // Laranja
      const Color(0xFF9B59B6), // Roxo
      const Color(0xFF1ABC9C), // Turquesa
      const Color(0xFFE67E22), // Laranja escuro
      const Color(0xFF3498DB), // Azul claro
      const Color(0xFFE91E63), // Rosa
      const Color(0xFF00BCD4), // Ciano
      const Color(0xFF8BC34A), // Verde claro
      const Color(0xFFFF9800), // Laranja vibrante
      const Color(0xFF795548), // Marrom
      const Color(0xFF607D8B), // Azul acinzentado
      const Color(0xFF3F51B5), // Índigo
      const Color(0xFF009688), // Verde-azulado
      const Color(0xFFFF5722), // Vermelho escuro
      const Color(0xFF673AB7), // Roxo escuro
      const Color(0xFFCDDC39), // Lima
      const Color(0xFFFFC107), // Âmbar
    ];

    // Usa um hash simples das iniciais para selecionar uma cor
    int hash = 0;
    for (int i = 0; i < iniciais.length; i++) {
      hash = iniciais.codeUnitAt(i) + ((hash << 5) - hash);
    }

    // Garante que o índice seja positivo e dentro do range
    final indice = hash.abs() % cores.length;
    return cores[indice];
  }

  @override
  Widget build(BuildContext context) {
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      constraints: BoxConstraints(maxHeight: screenHeight * 0.85),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboardHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Pesquisar Usuário',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF222222),
                      fontFamily: 'Inter',
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Image.asset(
                        'assets/images/lixinho.png',
                        width: 20,
                        height: 20,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Campo de pesquisa
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: TextField(
                autofocus: false,
                onChanged: (value) {
                  setState(() {
                    if (value.isEmpty) {
                      // Usa a lista original diretamente quando não há filtro
                      usuariosFiltrados = List.from(widget.usuariosDisponiveis);
                    } else {
                      // Filtra e mantém as referências originais
                      usuariosFiltrados = widget.usuariosDisponiveis
                          .where(
                            (usuario) => usuario['nome']
                                .toString()
                                .toLowerCase()
                                .contains(value.toLowerCase()),
                          )
                          .toList();
                    }
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Digite o nome do usuário...',
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Color(0xFF666666),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFF2176AE),
                      width: 2,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            // Lista de usuários
            Expanded(
              child: usuariosFiltrados.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'Nenhum usuário encontrado',
                        style: TextStyle(
                          fontSize: 16,
                          color: Color(0xFF888888),
                          fontFamily: 'Inter',
                        ),
                      ),
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: usuariosFiltrados.length,
                      itemBuilder: (context, i) {
                        final usuario = usuariosFiltrados[i];
                        // Extrai o nome de forma robusta
                        final nomeRaw = usuario['nome'];
                        String nome = '';
                        if (nomeRaw != null) {
                          nome = nomeRaw.toString().trim();
                        }
                        final iniciais = _getIniciais(nome);
                        final cor = _getCorParaIniciais(iniciais);
                        return InkWell(
                          onTap: () {
                            debugPrint(
                                '═══════════════════════════════════════');
                            debugPrint('🔍 USUÁRIO CLICADO');
                            debugPrint(
                                '═══════════════════════════════════════');
                            debugPrint('🔍 Índice: $i');
                            debugPrint('🔍 Nome extraído: "$nome"');
                            debugPrint(
                                '🔍 Dados completos do usuário: $usuario');
                            debugPrint(
                                '🔍 Tipo do nome: ${usuario['nome'].runtimeType}');
                            debugPrint(
                                '🔍 Nome isNotEmpty: ${nome.isNotEmpty}');

                            // Tenta obter o nome de diferentes formas
                            String nomeFinal = nome;
                            if (nomeFinal.isEmpty) {
                              // Tenta obter diretamente
                              nomeFinal = usuario['nome'] as String? ?? '';
                              debugPrint('🔍 Tentativa 2 - Nome: "$nomeFinal"');
                            }
                            if (nomeFinal.isEmpty) {
                              // Tenta como dynamic
                              final nomeDynamic = usuario['nome'];
                              if (nomeDynamic != null) {
                                nomeFinal = nomeDynamic.toString();
                                debugPrint(
                                    '🔍 Tentativa 3 - Nome: "$nomeFinal"');
                              }
                            }

                            if (nomeFinal.isNotEmpty) {
                              debugPrint(
                                  '✅ Chamando callback com usuário completo');
                              // Passa o objeto completo do usuário, não apenas o nome
                              widget.onUsuarioSelecionado(usuario);
                            } else {
                              debugPrint(
                                  '❌ ERRO: Não foi possível extrair o nome do usuário!');
                              debugPrint('❌ Dados do usuário: $usuario');
                            }
                            debugPrint(
                                '═══════════════════════════════════════');
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 16,
                            ),
                            decoration: const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: Color(0xFFF0F0F0),
                                  width: 1,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: cor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      iniciais,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        fontFamily: 'Inter',
                                      ),
                                    ),
                                  ),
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
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF222222),
                                          fontFamily: 'Inter',
                                        ),
                                      ),
                                      if (usuario['email'] != null)
                                        Text(
                                          usuario['email'] as String,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: Color(0xFF888888),
                                            fontFamily: 'Inter',
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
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
    );
  }
}
