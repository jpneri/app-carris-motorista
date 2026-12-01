import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui';
import '../notifications/notifications_page.dart';
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/skeleton_loader.dart';
import '../api/recompensa_service.dart';
import '../api/auth_service.dart';
import 'package:http/http.dart' as http;
import 'dart:developer' as developer;

// ValueNotifier para notificar quando a página de minhas trocas deve recarregar
final ValueNotifier<bool> minhasTrocasPageRefreshNotifier =
    ValueNotifier<bool>(false);

class MyExchangesPage extends StatefulWidget {
  final Function(int)? onNavigate;

  const MyExchangesPage({
    super.key,
    this.onNavigate,
  });

  @override
  State<MyExchangesPage> createState() => _MyExchangesPageState();

  /// Método estático para forçar refresh da página de minhas trocas
  static void refresh() {
    minhasTrocasPageRefreshNotifier.value =
        !minhasTrocasPageRefreshNotifier.value;
  }
}

class _MyExchangesPageState extends State<MyExchangesPage> {
  String? _selectedFilter;
  String? _selectedStatus;
  final List<String> _filters = ['Experiências', 'Produtos', 'Serviços'];
  final List<String> _statusFilters = [
    'Pendente',
    'Confirmada',
    'Disponível',
    'Retirada'
  ];

  // Lista de trocas da API
  List<Map<String, dynamic>> _exchanges = [];
  bool _isLoading = false;
  DateTime? _lastLoadTime;
  bool _isFirstLoad = true;

  @override
  void initState() {
    super.initState();
    // Escuta notificações de refresh
    minhasTrocasPageRefreshNotifier.addListener(_onRefreshNotified);
    _initializeData();
  }

  @override
  void dispose() {
    minhasTrocasPageRefreshNotifier.removeListener(_onRefreshNotified);
    super.dispose();
  }

  void _onRefreshNotified() {
    developer.log('🔄 Minhas Trocas: Notificação de refresh recebida');
    // Mostra skeleton e recarrega dados
    setState(() {
      _isLoading = true;
    });
    _loadExchanges();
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
      developer
          .log('🔄 Página Minhas Trocas aberta - forçando recarregamento...');
      // Mostra skeleton enquanto carrega
      setState(() {
        _isLoading = true;
      });
      _loadExchanges();
    }
  }

  Future<void> _initializeData() async {
    developer.log('Iniciando carregamento de dados');
    setState(() {
      _isLoading = true;
    });

    await _loadExchanges();

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _loadExchanges() async {
    try {
      _lastLoadTime = DateTime.now();
      developer.log('Carregando trocas da API');

      // Atualiza dados do usuário (pontos) antes de carregar trocas
      final authService = AuthService(http.Client());
      await authService.refreshUserData();

      final recompensaService = RecompensaService(http.Client(), authService);
      final trocas = await recompensaService.getMinhasTrocas();

      if (mounted) {
        setState(() {
          _exchanges = trocas;
          _isLoading = false; // Esconde skeleton após carregar
          developer.log('Trocas carregadas: ${_exchanges.length}');
        });
      }
    } catch (e) {
      developer.log('Erro ao carregar trocas: $e');
      if (mounted) {
        setState(() {
          _exchanges = [];
          _isLoading = false; // Esconde skeleton mesmo em caso de erro
        });
      }
    }
  }

  Future<void> _refreshData() async {
    developer.log('Atualizando dados');
    setState(() {
      _isLoading = true;
    });
    await _loadExchanges();
  }

  void _onFilterSelected(String filter) async {
    developer.log('Filtro selecionado: $filter');
    developer.log('Filtro anterior: $_selectedFilter');

    // Primeiro atualiza os dados
    await _refreshData();

    setState(() {
      if (_selectedFilter == filter) {
        _selectedFilter = null;
        _selectedStatus = null;
        developer.log('Removendo filtro, voltando para todos');
      } else {
        _selectedFilter = filter;
        developer.log('Aplicando novo filtro: $filter');
      }
    });

    // Força uma nova atualização após aplicar o filtro
    await _refreshData();
  }

  void _onStatusSelected(String status) async {
    setState(() {
      _selectedStatus = status;
    });
    await _refreshData();
  }

  List<Map<String, dynamic>> get filteredExchanges {
    developer.log('Total de trocas antes do filtro: ${_exchanges.length}');
    developer.log('Filtro atual: $_selectedFilter');
    developer.log('Status atual: $_selectedStatus');

    final filtered = _exchanges.where((exchange) {
      // Verifica se os campos necessários existem
      if (!exchange.containsKey('title') ||
          !exchange.containsKey('category') ||
          !exchange.containsKey('status')) {
        developer
            .log('Troca ignorada por falta de campos obrigatórios: $exchange');
        return false;
      }

      final tipo = exchange['tipo'] as String? ?? '';
      final categoria = exchange['category'] as String? ?? '';

      developer.log(
          'Verificando troca - Título: ${exchange['title']}, Tipo: $tipo, Categoria: $categoria, Status: ${exchange['status']}');

      // Filtro por categoria (usa o campo 'category' que já está formatado)
      bool matchCategory =
          _selectedFilter == null || categoria == _selectedFilter;
      bool matchStatus =
          _selectedStatus == null || exchange['status'] == _selectedStatus;

      final isMatch = matchCategory && matchStatus;
      developer.log(
          'Troca "${exchange['title']}" - matchCategory: $matchCategory, matchStatus: $matchStatus, isMatch: $isMatch');

      return isMatch;
    }).toList();

    developer.log('Total de trocas após filtro: ${filtered.length}');
    if (filtered.isEmpty) {
      developer.log('Nenhuma troca encontrada com os filtros atuais');
    } else {
      developer
          .log('Trocas filtradas: ${filtered.map((e) => e['title']).toList()}');
    }
    return filtered;
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Pendente':
        return Colors.red;
      case 'Confirmada':
        return Colors.green;
      case 'Disponível':
        return Colors.blue;
      case 'Retirada':
        return Colors.black;
      default:
        return Colors.black;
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

    final filteredItems = filteredExchanges;
    developer.log('Construindo widget com ${filteredItems.length} itens');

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
                        if (widget.onNavigate != null) {
                          widget.onNavigate!(4);
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const NotificationsPage(),
                            ),
                          );
                        }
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
                    UserPointsDisplay(
                      textColor: Color(0xFF333333),
                      onTap: () {
                        if (widget.onNavigate != null) {
                          widget.onNavigate!(5);
                        }
                      },
                    ),
                    const SizedBox(width: 30),
                    NotificationIcon(onNavigate: (index) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const NotificationsPage(),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            // Container com nome e pontos

            // Título da página
            Container(
              padding: const EdgeInsets.only(
                  left: 12, right: 12, top: 12, bottom: 8),
              color: Colors.white,
              child: Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (widget.onNavigate != null) {
                          widget.onNavigate!(4);
                        } else {
                          Navigator.pop(context);
                        }
                      },
                      borderRadius: BorderRadius.circular(24),
                      child: Padding(
                        padding: const EdgeInsets.all(6.0),
                        child: Icon(Icons.arrow_back_ios_new,
                            color: Colors.black, size: 24),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Minhas Trocas',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF333333),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.only(left: 16),
              margin: const EdgeInsets.only(right: 16),
              height: 40,
              decoration: BoxDecoration(
                color:
                    _selectedFilter == null ? Colors.white : Colors.transparent,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  if (_selectedFilter != null)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => _onFilterSelected(_selectedFilter!),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(
                            color: Color(0x99333333),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  if (_selectedFilter == null)
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _filters
                              .map((filter) => Container(
                                    margin: const EdgeInsets.only(right: 8),
                                    child: TextButton(
                                      onPressed: () =>
                                          _onFilterSelected(filter),
                                      style: TextButton.styleFrom(
                                        backgroundColor:
                                            const Color(0x99333333),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 20,
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                      ),
                                      child: Text(
                                        filter,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          fontFamily: 'Inter',
                                        ),
                                      ),
                                    ),
                                  ))
                              .toList(),
                        ),
                      ),
                    )
                  else ...[
                    if (_selectedStatus == null) ...[
                      Container(
                        padding: const EdgeInsets.all(0),
                        margin: const EdgeInsets.only(right: 8),
                        height: 40,
                        decoration: BoxDecoration(
                          color: _selectedFilter == null
                              ? Colors.white
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(150),
                        ),
                        child: TextButton(
                          onPressed: null,
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFFFFD700),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            elevation: 2,
                          ),
                          child: Text(
                            _selectedFilter!,
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Inter',
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  ..._statusFilters
                                      .map((status) => Container(
                                            margin:
                                                const EdgeInsets.only(right: 8),
                                            child: TextButton(
                                              onPressed: () =>
                                                  _onStatusSelected(status),
                                              style: TextButton.styleFrom(
                                                backgroundColor:
                                                    const Color(0x99333333),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 20,
                                                  vertical: 10,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                              ),
                                              child: Text(
                                                status,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                  fontFamily: 'Inter',
                                                ),
                                              ),
                                            ),
                                          ))
                                      .toList(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      Container(
                        margin: const EdgeInsets.all(0),
                        padding: const EdgeInsets.all(0),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3D6),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: null,
                              style: TextButton.styleFrom(
                                backgroundColor: const Color(0xFFFFD700),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                elevation: 2,
                              ),
                              child: Text(
                                _selectedFilter!,
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Inter',
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _selectedStatus = null;
                                });
                              },
                              style: TextButton.styleFrom(
                                backgroundColor: const Color(0xFFFFF3D6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                enableFeedback: false,
                                splashFactory: NoSplash.splashFactory,
                              ),
                              child: Text(
                                _selectedStatus!,
                                style: const TextStyle(
                                  color: Color(0xFF333333),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Inter',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 0),
            // Conteúdo principal
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshData,
                child: _isLoading
                    ? const VerticalListSkeleton(
                        itemCount: 4, itemHeight: 100, shrinkWrap: true)
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (filteredItems.isEmpty)
                              const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(16.0),
                                  child: Text(
                                    'Nenhuma troca encontrada',
                                    style: TextStyle(
                                      color: Color(0xFF666666),
                                      fontSize: 16,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                              )
                            else
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(
                                    color: const Color(0xFFEEEEEE),
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Column(
                                  children: filteredItems.map((exchange) {
                                    final title =
                                        exchange['title'] as String? ??
                                            'Sem título';
                                    final category =
                                        exchange['category'] as String? ??
                                            'Sem categoria';
                                    final status =
                                        exchange['status'] as String? ??
                                            'Pendente';

                                    developer.log(
                                        'Renderizando item - Título: $title, Categoria: $category, Status: $status');

                                    return _buildExchangeItem(
                                      context,
                                      exchange,
                                      title,
                                      category,
                                      status,
                                      _getStatusColor(status),
                                    );
                                  }).toList(),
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

  BottomNavigationBarItem _buildNavItem(String imagePath, String label) {
    return BottomNavigationBarItem(
      icon: Image.asset(
        imagePath,
        width: 24,
        height: 24,
        color: const Color(0xFF666666),
      ),
      label: label,
    );
  }

  Widget _buildFilterButton(String text, bool isSelected) {
    return Container(
      margin: const EdgeInsets.only(right: 10),
      child: TextButton(
        onPressed: () {},
        style: TextButton.styleFrom(
          backgroundColor: isSelected
              ? const Color.fromARGB(255, 222, 227, 230)
              : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: isSelected
                  ? const Color.fromARGB(255, 236, 236, 237)
                  : Colors.grey[300]!,
            ),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isSelected ? Colors.grey[600] : Colors.grey[600],
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildExchangeItem(
    BuildContext context,
    Map<String, dynamic> exchange,
    String title,
    String category,
    String status,
    Color statusColor,
  ) {
    return InkWell(
      onTap: () => _showExchangeDetails(context, exchange),
      child: Container(
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: Color(0xFFEEEEEE),
              width: 1,
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF333333),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    category,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: Color(0xFF666666),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    status,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: statusColor,
                    ),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    exchange['description'] as String? ?? 'Breve Instrução',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: Color(0xFF666666),
                    ),
                    textAlign: TextAlign.end,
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

  void _showExchangeDetails(
    BuildContext context,
    Map<String, dynamic> exchange,
  ) {
    final title = exchange['title'] as String? ?? 'Sem título';
    final category = exchange['category'] as String? ?? '';
    final status = exchange['status'] as String? ?? 'Pendente';
    final imagemUrl =
        exchange['imagem_url'] as String? ?? exchange['image'] as String?;
    final valor = exchange['valor'] as int? ?? 0;
    final moeda = exchange['moeda'] as String? ?? 'ouro';
    final dataFormatada = exchange['exchangeDate'] as String? ?? '';
    final instrucoes = exchange['instrucoes'] as String? ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 5,
                    margin: const EdgeInsets.only(top: 8, bottom: 18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0E0E0),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                Stack(
                  children: [
                    Container(
                      width: double.infinity,
                      height: 110,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F7F7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: imagemUrl != null && imagemUrl.isNotEmpty
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: Image.network(
                                imagemUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return const Center(
                                    child: Icon(Icons.image,
                                        size: 36, color: Color(0xFFCCCCCC)),
                                  );
                                },
                              ),
                            )
                          : const Center(
                              child: Icon(Icons.person,
                                  size: 36, color: Color(0xFFCCCCCC)),
                            ),
                    ),
                    Positioned(
                      top: 16,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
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
                          children: [
                            Image.asset(
                              moeda == 'prata'
                                  ? 'assets/images/diamante.png'
                                  : 'assets/images/estela.png',
                              width: 20,
                              height: 20,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              valor.toString(),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _getStatusColor(status),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        category.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  dataFormatada.isNotEmpty
                      ? 'Trocado em $dataFormatada'
                      : 'Data não disponível',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF888888),
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 18),
                _ExchangeStatusStepper(status: status),
                const SizedBox(height: 20),
                const Text(
                  'Instruções',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  instrucoes.isNotEmpty
                      ? instrucoes
                      : 'Não há instruções disponíveis para esta troca.',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF888888),
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: status == 'Pendente'
                      ? ElevatedButton(
                          onPressed: () async {
                            _showExitConfirmationDialog(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            elevation: 0,
                          ),
                          child: const Text(
                            'Cancelar',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Inter',
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showExitConfirmationDialog(BuildContext context) {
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
                      'Cancelar Troca',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Tem certeza que deseja cancelar esta troca?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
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
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                  color: Color(0xFF2176AE), width: 2),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'Não',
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
                              Navigator.pop(context);
                              // Aqui pode executar a ação de cancelamento da troca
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

  Widget _buildStatusStep(String label, bool isActive, String currentStatus) {
    bool isCompleted = false;
    Color stepColor = const Color(0xFFEEEEEE);

    // Define a cor e se está completo baseado no status atual
    switch (currentStatus) {
      case 'Pendente':
        if (label == 'Pendente') {
          stepColor = Colors.red;
          isCompleted = true;
        }
        break;
      case 'Confirmada':
        if (label == 'Pendente' || label == 'Confirmada') {
          stepColor = Colors.green;
          isCompleted = true;
        }
        break;
      case 'Disponível':
        if (label == 'Pendente' ||
            label == 'Confirmada' ||
            label == 'Disponível') {
          stepColor = Colors.blue;
          isCompleted = true;
        }
        break;
      case 'Retirada':
        stepColor = Colors.black;
        isCompleted = true;
        break;
    }

    return Column(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isCompleted ? stepColor : Colors.white,
            border: Border.all(
              color: stepColor,
              width: 2,
            ),
          ),
          child: isCompleted
              ? const Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 16,
                )
              : null,
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: isCompleted ? stepColor : const Color(0xFF666666),
            fontFamily: 'Inter',
          ),
        ),
      ],
    );
  }

  Widget _buildStatusLine(bool isActive, String currentStatus) {
    Color lineColor = const Color(0xFFEEEEEE);

    switch (currentStatus) {
      case 'Pendente':
        lineColor = Colors.red;
        break;
      case 'Confirmada':
        lineColor = Colors.green;
        break;
      case 'Disponível':
        lineColor = Colors.blue;
        break;
      case 'Retirada':
        lineColor = Colors.black;
        break;
    }

    return Expanded(
      child: Container(
        height: 2,
        color: isActive ? lineColor : const Color(0xFFEEEEEE),
      ),
    );
  }
}

// Stepper personalizado para trocas seguindo o padrão de Minhas Interações
class _ExchangeStatusStepper extends StatelessWidget {
  final String status;
  const _ExchangeStatusStepper({required this.status});

  @override
  Widget build(BuildContext context) {
    // Determinar cor ativa baseada no status
    Color activeColor = const Color(0xFFE1261C); // Vermelho padrão

    // Determinar step atual
    int currentStep = 0;
    List<String> steps = ['Pendente', 'Confirmada', 'Disponível', 'Retirada'];

    switch (status) {
      case 'Pendente':
        currentStep = 0;
        activeColor = const Color(0xFFE1261C); // Vermelho
        break;
      case 'Confirmada':
        currentStep = 1;
        activeColor = const Color(0xFF4CAF50); // Verde
        break;
      case 'Disponível':
        currentStep = 2;
        activeColor = const Color(0xFF2196F3); // Azul
        break;
      case 'Retirada':
        currentStep = 3;
        activeColor = const Color(0xFF333333); // Preto
        break;
    }

    final screenWidth = MediaQuery.of(context).size.width;
    const double circleSize = 20;
    const double lineHeight = 2;

    // Calcular largura responsiva baseada na tela
    final double stepperWidth = screenWidth * 0.85; // 85% da largura da tela
    // Com MainAxisAlignment.spaceBetween, os 4 containers de largura itemWidth são distribuídos
    // O primeiro container começa em 0, o último termina em stepperWidth
    final double itemWidth =
        (stepperWidth - circleSize * 4) / 4; // Largura dos containers
    // Distância entre os centros dos círculos consecutivos: (stepperWidth - itemWidth) / 3
    final double circleSpacing = (stepperWidth - itemWidth) / 3;

    return Column(
      children: [
        Center(
          child: SizedBox(
            width: stepperWidth,
            height: circleSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Linha horizontal completa (fundo cinza) - conecta todos os círculos
                // Com spaceBetween: primeiro círculo centro em itemWidth/2, último em stepperWidth - itemWidth/2
                // Borda direita do primeiro círculo: itemWidth/2 + circleSize/2
                // Borda esquerda do último círculo: stepperWidth - itemWidth/2 - circleSize/2
                // Largura total: (stepperWidth - itemWidth/2 - circleSize/2) - (itemWidth/2 + circleSize/2) = stepperWidth - itemWidth - circleSize
                Positioned(
                  left: itemWidth / 2 + circleSize / 2,
                  width: stepperWidth - itemWidth - circleSize,
                  top: (circleSize - lineHeight) / 2,
                  child: Container(
                    height: lineHeight,
                    color: const Color(0xFFCCCCCC),
                  ),
                ),
                // Linha horizontal - parte ativa (conecta todas as bolinhas marcadas até o currentStep)
                // A linha vai da borda direita do círculo 0 até a borda esquerda do círculo currentStep
                // Centro do círculo 0: itemWidth/2
                // Centro do círculo i: itemWidth/2 + circleSpacing * i
                // Borda direita do círculo 0: itemWidth/2 + circleSize/2
                // Borda esquerda do círculo currentStep: itemWidth/2 + circleSpacing * currentStep - circleSize/2
                // Largura: (itemWidth/2 + circleSpacing * currentStep - circleSize/2) - (itemWidth/2 + circleSize/2) = circleSpacing * currentStep - circleSize
                if (currentStep > 0)
                  Positioned(
                    left: itemWidth / 2 + circleSize / 2,
                    width: circleSpacing * currentStep - circleSize,
                    top: (circleSize - lineHeight) / 2,
                    child: Container(
                      height: lineHeight,
                      color: activeColor,
                    ),
                  ),
                // Bolinhas
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(4, (i) {
                    // Uma bolinha está marcada se: é o step atual OU está antes do step atual
                    // Pendente (0): apenas i=0 marcada
                    // Confirmada (1): i=0 e i=1 marcadas
                    // Disponível (2): i=0, i=1 e i=2 marcadas
                    // Retirada (3): todas (i=0,1,2,3) marcadas
                    final isMarked = i <= currentStep;
                    return Container(
                      width: itemWidth,
                      alignment: Alignment.center,
                      height: circleSize,
                      child: Container(
                        width: circleSize,
                        height: circleSize,
                        decoration: BoxDecoration(
                          color: isMarked ? activeColor : Colors.white,
                          border: Border.all(
                            color: isMarked
                                ? activeColor
                                : const Color(0xFFCCCCCC),
                            width: 2,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: isMarked
                            ? const Icon(Icons.check,
                                color: Colors.white, size: 12)
                            : null,
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: SizedBox(
            width: stepperWidth,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(4, (i) {
                // Texto marcado se a bolinha correspondente está marcada
                final isMarked = i <= currentStep;
                return SizedBox(
                  width: itemWidth,
                  child: Align(
                    alignment: Alignment.center,
                    child: Text(
                      steps[i],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: screenWidth > 350
                            ? 12
                            : 10, // Fonte menor em telas pequenas
                        color: isMarked ? activeColor : const Color(0xFF888888),
                        fontWeight:
                            isMarked ? FontWeight.w700 : FontWeight.w400,
                        fontFamily: 'Inter',
                        overflow: TextOverflow.ellipsis,
                      ),
                      softWrap: false,
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }
}
