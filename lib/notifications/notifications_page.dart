import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../app_navigator.dart';
import '../home/main_navigation.dart';
import '../widgets/user_points_display.dart';
import '../widgets/skeleton_loader.dart';
import '../api/notificacoes_service.dart';
import '../api/auth_service.dart';
import '../services/global_refresh_service.dart';
import '../services/notification_action_navigator.dart';
import 'notification_settings_page.dart';

// ValueNotifier para notificar quando a página de notificações deve recarregar
final ValueNotifier<bool> notificationsPageRefreshNotifier =
    ValueNotifier<bool>(false);

class NotificationsPage extends StatefulWidget {
  final Function(int)? onNavigate;
  const NotificationsPage({super.key, this.onNavigate});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();

  /// Método estático para forçar refresh da página de notificações
  static void refresh() {
    notificationsPageRefreshNotifier.value =
        !notificationsPageRefreshNotifier.value;
  }
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool _isSelectionMode = false;
  final Set<int> _selectedItems = {}; // Agora usa IDs reais
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;
  int _naoLidas = 0;
  DateTime? _lastLoadTime;
  bool _isFirstLoad = true;
  bool _alreadyMarkedAsRead =
      false; // Flag para marcar todas como lidas apenas uma vez

  NotificacoesPaginacao? _paginacao;
  bool _carregandoMais = false;
  /// Filtro `tipo` da API (`null` = todos).
  String? _filtroTipo;

  /// IDs da API podem vir como int, num ou string — evita falhas ao selecionar/apagar.
  static int? _parseNotificacaoId(Map<String, dynamic> n) {
    final v = n['id'];
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim());
    return null;
  }

  static Map<String, dynamic>? _acaoAsMap(Map<String, dynamic> notification) {
    final raw = notification['acao'];
    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = json.decode(raw);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    return null;
  }

  static bool _acaoPareceNavegavel(Map<String, dynamic>? acao) {
    if (acao == null) return false;
    final t = acao['tipo']?.toString().toLowerCase().trim();
    return t == 'navegar';
  }

  @override
  void initState() {
    super.initState();
    // Escuta notificações de refresh
    notificationsPageRefreshNotifier.addListener(_onRefreshNotified);
    // Reseta a flag quando a página é criada
    _alreadyMarkedAsRead = false;
    _loadNotificacoes(reset: true);
  }

  @override
  void dispose() {
    notificationsPageRefreshNotifier.removeListener(_onRefreshNotified);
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
      debugPrint('🔄 Página Notificações aberta - forçando recarregamento...');
      _loadNotificacoes(reset: true);
    }
  }

  void _onRefreshNotified() {
    debugPrint('🔄 Notificações: Notificação de refresh recebida');
    _loadNotificacoes(reset: true);
  }

  Future<void> _loadNotificacoes({bool reset = true}) async =>
      _fetchPage(reset: reset);

  /// [reset] redefine lista e volta à página 1; `false` anexa (scroll infinito).
  Future<void> _fetchPage({required bool reset}) async {
    if (reset) {
      _paginacao = null;
    }

    if (!reset &&
        ((_paginacao != null && !_paginacao!.temMaisPaginas) ||
            _carregandoMais)) {
      return;
    }

    _lastLoadTime = DateTime.now();

    final paginaPedida =
        reset ? 1 : ((_paginacao?.paginaAtual ?? 0) + 1).clamp(1, 9999);

    if (reset) {
      setState(() {
        _isLoading = true;
      });
    } else {
      setState(() {
        _carregandoMais = true;
      });
    }

    try {
      final authService = AuthService(http.Client());
      final notificacoesService =
          NotificacoesService(http.Client(), authService);

      final response = await notificacoesService.getNotificacoes(
        pagina: paginaPedida,
        porPagina: 20,
        tipo: _filtroTipo,
      );

      if (response != null && response['success'] == true) {
        final data = response['data'] as Map<String, dynamic>;
        final notificacoes = data['notificacoes'] as List? ?? [];
        final batch =
            notificacoes.map((n) => n as Map<String, dynamic>).toList();
        final meta = NotificacoesPaginacao.tryParse(data);

        setState(() {
          if (reset) {
            _notifications = batch;
          } else {
            _notifications.addAll(batch);
          }
          _paginacao = meta;
          _naoLidas = data['nao_lidas'] as int? ?? _naoLidas;
          _isLoading = false;
          _carregandoMais = false;
        });

        if (reset &&
            !_alreadyMarkedAsRead &&
            _naoLidas > 0) {
          _alreadyMarkedAsRead = true;
          await _marcarTodasComoLidas();
        }
      } else {
        setState(() {
          _isLoading = false;
          _carregandoMais = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar notificações: $e');
      setState(() {
        _isLoading = false;
        _carregandoMais = false;
      });
    }
  }

  bool _onScrollPagination(ScrollNotification n) {
    if (_carregandoMais || _isLoading) return false;
    if (_paginacao == null || !_paginacao!.temMaisPaginas) return false;
    if (n.metrics.pixels < n.metrics.maxScrollExtent - 160) {
      return false;
    }
    _fetchPage(reset: false);
    return false;
  }

  String _tituloLinha(Map<String, dynamic> n) {
    final t = (n['titulo'] as String?)?.trim();
    if (t != null && t.isNotEmpty) return t;
    return (n['mensagem'] as String?) ?? '';
  }

  String _subtituloLinha(Map<String, dynamic> n) {
    final s = (n['subtitulo'] as String?)?.trim();
    if (s != null && s.isNotEmpty) return s;
    final m = (n['mensagem'] as String?)?.trim();
    final t = (n['titulo'] as String?)?.trim();
    if (t != null && t.isNotEmpty && m != null && m.isNotEmpty) {
      return m;
    }
    return '';
  }

  String? _imageUrlLinha(Map<String, dynamic> n) {
    final u = n['imagem'];
    if (u is String && u.startsWith('http')) return u.trim();
    return null;
  }

  /// Marca todas as notificações não lidas como lidas
  Future<void> _marcarTodasComoLidas() async {
    try {
      // Coleta os IDs de todas as notificações não lidas
      final idsNaoLidas = <int>[];
      for (var notification in _notifications) {
        final isRead = notification['lida'] as bool? ?? false;
        if (!isRead) {
          final id = _parseNotificacaoId(notification);
          if (id != null) {
            idsNaoLidas.add(id);
          }
        }
      }

      if (idsNaoLidas.isEmpty) {
        return;
      }

      final authService = AuthService(http.Client());
      final notificacoesService =
          NotificacoesService(http.Client(), authService);

      bool success;
      if (idsNaoLidas.length == 1) {
        success = await notificacoesService.marcarComoLida(idsNaoLidas[0]);
      } else {
        success = await notificacoesService.marcarVariasComoLidas(idsNaoLidas);
      }

      if (success) {
        // Atualiza o estado local
        setState(() {
          for (var notification in _notifications) {
            final nid = _parseNotificacaoId(notification);
            if (nid != null && idsNaoLidas.contains(nid)) {
              notification['lida'] = true;
            }
          }
          _naoLidas = 0;
        });

        // Notifica atualização global para atualizar o ícone externo
        GlobalRefreshService.refreshPointsAndNotifications();
      }
    } catch (e) {
      debugPrint('Erro ao marcar todas como lidas: $e');
    }
  }

  bool get _areAllSelected =>
      _selectedItems.length == _notifications.length &&
      _notifications.isNotEmpty;

  Future<void> _onNotificationRowTap(int index) async {
    if (_isSelectionMode) {
      _toggleRowSelection(index);
      return;
    }
    /// Toque na linha: sempre marca para exclusão (modo seleção), como antes.
    /// Notificações novas costumam trazer `acao` com `navegar` — navegar só pelo
    /// ícone ou long press evita regressão em que o toque já não seleccionava.
    _toggleRowSelection(index);
  }

  Future<void> _abrirAcaoNotificacao(int index) async {
    if (!mounted) return;
    final notification = _notifications[index];
    final acaoMap = _acaoAsMap(notification);
    if (acaoMap == null || !_acaoPareceNavegavel(acaoMap)) return;

    final id = _parseNotificacaoId(notification);
    final isUnread = !(notification['lida'] as bool? ?? false);

    /// Quando esta página foi empilhada com [Navigator.push] (ex.: ícone do sininho),
    /// `switchTab` só mudava o conteúdo por baixo e o utilizador continuava na lista.
    final nav = Navigator.of(context);
    final overlayLista = nav.canPop();

    Future<void> aposSucessoMarcar() async {
      if (id == null || !isUnread) return;
      if (mounted) {
        await _marcarComoLida(id, index);
      } else {
        await _marcarComoLidaSoApi(id);
      }
    }

    Future<void> executarDestino() async {
      final ctx = rootNavigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) return;

      final opened = await NotificationActionNavigator.navigateIfPossible(
        ctx,
        acao: acaoMap,
        onShellNavigate: widget.onNavigate,
      );

      if (opened) await aposSucessoMarcar();
    }

    if (overlayLista) {
      nav.pop();
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await executarDestino();
      });
    } else {
      await executarDestino();
    }
  }

  /// Após ter feito [Navigator.pop], o estado pode estar desmontado — só API + refresh global.
  static Future<void> _marcarComoLidaSoApi(int id) async {
    try {
      final authService = AuthService(http.Client());
      final notificacoesService =
          NotificacoesService(http.Client(), authService);
      final ok = await notificacoesService.marcarComoLida(id);
      if (ok) {
        GlobalRefreshService.refreshPointsAndNotifications();
      }
    } catch (e) {
      debugPrint('marcar como lida ( só API ): $e');
    }
  }

  void _toggleRowSelection(int index) {
    final notification = _notifications[index];
    final id = _parseNotificacaoId(notification);
    if (id == null) {
      debugPrint('Notificações: item sem id válido ao alternar seleção.');
      return;
    }

    setState(() {
      if (!_isSelectionMode) {
        _isSelectionMode = true;
        _selectedItems.add(id);
      } else {
        if (_selectedItems.contains(id)) {
          _selectedItems.remove(id);
          if (_selectedItems.isEmpty) {
            _isSelectionMode = false;
          }
        } else {
          _selectedItems.add(id);
        }
      }
    });
  }

  void _toggleSelectAll() {
    setState(() {
      if (_areAllSelected) {
        _selectedItems.clear();
        _isSelectionMode = false;
      } else {
        _selectedItems.clear();
        for (var notification in _notifications) {
          final id = _parseNotificacaoId(notification);
          if (id != null) {
            _selectedItems.add(id);
          }
        }
      }
    });
  }

  Future<void> _deleteSelected() async {
    if (_selectedItems.isEmpty) return;

    try {
      final authService = AuthService(http.Client());
      final notificacoesService =
          NotificacoesService(http.Client(), authService);

      final ids = _selectedItems.toList();
      bool success;

      if (ids.length == 1) {
        success = await notificacoesService.deletarNotificacao(ids[0]);
      } else {
        success = await notificacoesService.deletarVariasNotificacoes(ids);
      }

      if (success) {
        // Recarrega as notificações após deletar
        await _loadNotificacoes(reset: true);
        setState(() {
          _selectedItems.clear();
          _isSelectionMode = false;
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao deletar notificações'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Erro ao deletar notificações: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao deletar notificações'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _marcarComoLida(int id, int index) async {
    try {
      final authService = AuthService(http.Client());
      final notificacoesService =
          NotificacoesService(http.Client(), authService);

      final success = await notificacoesService.marcarComoLida(id);

      if (success) {
        // Atualiza o estado local
        setState(() {
          _notifications[index]['lida'] = true;
          if (_naoLidas > 0) {
            _naoLidas--;
          }
        });
      }
    } catch (e) {
      debugPrint('Erro ao marcar como lida: $e');
    }
  }

  Future<void> _marcarSelecionadasComoLidas() async {
    if (_selectedItems.isEmpty) return;

    try {
      final authService = AuthService(http.Client());
      final notificacoesService =
          NotificacoesService(http.Client(), authService);

      final ids = _selectedItems.toList();
      bool success;

      if (ids.length == 1) {
        success = await notificacoesService.marcarComoLida(ids[0]);
      } else {
        success = await notificacoesService.marcarVariasComoLidas(ids);
      }

      if (success) {
        // Recarrega as notificações após marcar como lidas
        await _loadNotificacoes(reset: true);
        setState(() {
          _selectedItems.clear();
          _isSelectionMode = false;
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao marcar notificações como lidas'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Erro ao marcar como lidas: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao marcar notificações como lidas'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildTopLevel1(BuildContext context) {
    return Container(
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
              Navigator.pop(context);

              final mainNavState =
                  context.findAncestorStateOfType<State<MainNavigation>>();
              (mainNavState as dynamic)?._onItemTapped(4);
            },
            child: const CircleAvatar(
              radius: 20,
              backgroundColor: Color(0xFFFFC27D),
              child: Icon(Icons.person, color: Color(0xFFA62100)),
            ),
          ),
          const SizedBox(width: 12),
          const Text(
            'NÍVEL 1',
            style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF666666)),
          ),
          const Spacer(),
          const Row(
            children: [
              UserPointsDisplay(
                textColor: Color(0xFF333333),
              ),
            ],
          ),
          const SizedBox(width: 12),
          const SizedBox(
            height: 50,
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        left: 16,
        right: 12,
        bottom: 8,
      ),
      color: const Color(0xFFF8F8F8),
      child: Row(
        children: [
          Checkbox(
            value: _areAllSelected,
            onChanged: (bool? value) => _toggleSelectAll(),
            activeColor: Colors.black,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          const SizedBox(width: 4),
          const Text(
            'Selecionar tudo',
            style: TextStyle(
                fontFamily: 'Inter', fontSize: 16, color: Colors.black87),
          ),
          const Spacer(),
          // Botão para marcar como lidas
          if (_selectedItems.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.check_circle_outline,
                  color: Colors.black87, size: 28),
              onPressed: _marcarSelecionadasComoLidas,
              splashRadius: 24,
              padding: const EdgeInsets.all(6.0),
              constraints: const BoxConstraints(),
              tooltip: 'Marcar como lidas',
            ),
          IconButton(
            icon: const Icon(Icons.delete_outline,
                color: Colors.black87, size: 28),
            onPressed: _selectedItems.isEmpty ? null : _deleteSelected,
            splashRadius: 24,
            padding: const EdgeInsets.all(6.0),
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildNormalAppBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 16, right: 12, top: 8, bottom: 8),
      color: Colors.white,
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => Navigator.pop(context),
              borderRadius: BorderRadius.circular(24),
              child: const Padding(
                padding: EdgeInsets.all(6.0),
                child: Icon(Icons.arrow_back_ios_new,
                    color: Colors.black, size: 24),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            'Notificações',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
            ),
          ),
          const Spacer(),
          PopupMenuButton<String?>(
            icon: Icon(Icons.filter_list, color: Colors.grey[500], size: 28),
            tooltip: 'Filtrar por tipo',
            initialValue: _filtroTipo,
            onSelected: (v) {
              setState(() => _filtroTipo = v);
              _loadNotificacoes(reset: true);
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem<String?>(
                value: null,
                child: Text('Todos os tipos'),
              ),
              const PopupMenuItem(value: 'quiz', child: Text('quiz')),
              const PopupMenuItem(value: 'feedback', child: Text('feedback')),
              const PopupMenuItem(value: 'desafio', child: Text('desafio')),
              const PopupMenuItem(value: 'curso', child: Text('curso')),
              const PopupMenuItem(value: 'troca', child: Text('troca')),
              const PopupMenuItem(value: 'promocao', child: Text('promocao')),
              const PopupMenuItem(value: 'pontos', child: Text('pontos')),
            ],
          ),
          IconButton(
            icon: Icon(Icons.settings, color: Colors.grey[400], size: 28),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const NotificationSettingsPage(),
                ),
              );
            },
            splashRadius: 24,
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            padding: const EdgeInsets.all(6.0),
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF8F8F8),
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _isSelectionMode
                ? _buildSelectionBar(context)
                : _buildTopLevel1(context),
            _buildNormalAppBar(context),
            Divider(height: 1, thickness: 1, color: Colors.grey[200]),
            Expanded(
              child: _isLoading
                  ? const VerticalListSkeleton(itemCount: 5, itemHeight: 80)
                  : _notifications.isEmpty
                      ? const Center(
                          child: Text(
                            'Nenhuma notificação encontrada.',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              color: Color(0xFF666666),
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () async {
                            debugPrint(
                                '🔄 Pull-to-refresh acionado em Notificações!');
                            await _loadNotificacoes(reset: true);
                          },
                          child: NotificationListener<ScrollNotification>(
                            onNotification: _onScrollPagination,
                            child: ListView.builder(
                              padding: EdgeInsets.zero,
                              itemCount: _notifications.length +
                                  (_carregandoMais ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index >= _notifications.length) {
                                  return const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 20),
                                    child: Center(
                                      child: SizedBox(
                                        width: 28,
                                        height: 28,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    ),
                                  );
                                }

                                final notification = _notifications[index];
                                final id = _parseNotificacaoId(notification);
                                final isSelected =
                                    id != null && _selectedItems.contains(id);
                                final isUnread =
                                    !(notification['lida'] as bool? ?? false);
                                final expirada =
                                    notification['expirada'] == true;
                                final prioridadeAlta =
                                    (notification['prioridade'] as String?)
                                            ?.toLowerCase() ==
                                        'alta';

                                return _buildNotificationItem(
                                  context: context,
                                  title: _tituloLinha(notification),
                                  subtitle: _subtituloLinha(notification),
                                  imageUrl: _imageUrlLinha(notification),
                                  time:
                                      notification['data_formatada']
                                          as String? ??
                                          '',
                                  isUnread: isUnread,
                                  isSelectionMode: _isSelectionMode,
                                  isSelected: isSelected,
                                  expirada: expirada,
                                  prioridadeAlta: prioridadeAlta,
                                  onTap: () => _onNotificationRowTap(index),
                                  showOpenActionIcon:
                                      !_isSelectionMode &&
                                          _acaoPareceNavegavel(
                                            _acaoAsMap(notification),
                                          ),
                                  onOpenAction:
                                      () => _abrirAcaoNotificacao(index),
                                  onLongPress: () async {
                                    if (_isSelectionMode) return;
                                    final acao = _acaoAsMap(notification);
                                    if (acao != null &&
                                        _acaoPareceNavegavel(acao) &&
                                        mounted) {
                                      await _abrirAcaoNotificacao(index);
                                      return;
                                    }
                                    final pid = _parseNotificacaoId(notification);
                                    if (pid != null && isUnread) {
                                      await _marcarComoLida(pid, index);
                                    }
                                  },
                                  index: index,
                                );
                              },
                            ),
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationItem({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String? imageUrl,
    required String time,
    required bool isUnread,
    required bool isSelectionMode,
    required bool isSelected,
    required bool expirada,
    required bool prioridadeAlta,
    required VoidCallback onTap,
    required VoidCallback onLongPress,
    required int index,
    bool showOpenActionIcon = false,
    VoidCallback? onOpenAction,
  }) {
    final Color backgroundColor =
        isSelected ? Colors.yellow.shade100 : Colors.white;

    Widget leading;
    if (isSelectionMode) {
      leading = _buildCircularCheckbox(isSelected);
    } else if (imageUrl != null && imageUrl.isNotEmpty) {
      leading = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          imageUrl,
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildAvatarWithIndicator(isUnread),
        ),
      );
    } else {
      leading = _buildAvatarWithIndicator(isUnread);
    }

    final rowBody = InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: EdgeInsets.only(
          left: 16,
          top: 15,
          bottom: 15,
          right: showOpenActionIcon ? 6 : 16,
        ),
        decoration: BoxDecoration(
          color: backgroundColor,
          border: Border(
            bottom: BorderSide(
              color: Colors.grey[200]!,
              width: 1,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            leading,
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
                      fontWeight: FontWeight.normal,
                      color: Colors.black87,
                      height: 1.4,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.normal,
                        color: Colors.black54,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    time,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                  if (prioridadeAlta) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Alta',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.red.shade700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final Widget content = showOpenActionIcon && onOpenAction != null
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: rowBody),
              IconButton(
                icon: Icon(
                  Icons.open_in_new_rounded,
                  size: 22,
                  color: Colors.grey[600],
                ),
                tooltip: 'Abrir destino',
                onPressed: onOpenAction,
                padding: const EdgeInsets.only(top: 8, right: 4),
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              ),
            ],
          )
        : rowBody;

    if (expirada) {
      return Opacity(opacity: 0.55, child: content);
    }
    return content;
  }

  Widget _buildAvatarWithIndicator(bool isUnread) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: Colors.grey[200],
          child: Icon(Icons.person, color: Colors.grey[400], size: 24),
        ),
        if (isUnread)
          Positioned(
            top: -2,
            left: -2,
            child: Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCircularCheckbox(bool isSelected) {
    final Color checkboxColor =
        isSelected ? const Color(0xFFFFDD00) : Colors.transparent;
    final Color borderColor =
        isSelected ? const Color(0xFFFFDD00) : Colors.grey.shade400;

    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: checkboxColor,
          shape: BoxShape.circle,
          border: Border.all(color: borderColor, width: 2),
        ),
        child: isSelected
            ? const Icon(Icons.check, size: 16, color: Colors.black)
            : null,
      ),
    );
  }
}
