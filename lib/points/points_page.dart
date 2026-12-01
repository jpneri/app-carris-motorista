import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../notifications/notifications_page.dart';
import '../widgets/user_points_display.dart';
import '../widgets/user_level_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/skeleton_loader.dart';
import '../api/transacoes_service.dart';
import '../api/auth_service.dart';

// ValueNotifier para notificar quando a página de pontos deve recarregar
final ValueNotifier<bool> pontosPageRefreshNotifier =
    ValueNotifier<bool>(false);

class PontosPagina extends StatefulWidget {
  final Function(int)? onNavigate;

  const PontosPagina({
    super.key,
    this.onNavigate,
  });

  @override
  State<PontosPagina> createState() => _PontosPaginaState();

  /// Método estático para forçar refresh da página de pontos
  static void refresh() {
    pontosPageRefreshNotifier.value = !pontosPageRefreshNotifier.value;
  }
}

class _PontosPaginaState extends State<PontosPagina>
    with WidgetsBindingObserver {
  String _selectedFilter = 'Todos';
  List<Map<String, dynamic>> _transactions = [];
  bool _isLoading = true;
  DateTime? _lastLoadTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    debugPrint('📱 PontosPagina: initState chamado');

    // Escuta notificações de refresh
    pontosPageRefreshNotifier.addListener(_onRefreshNotified);

    _loadTransacoes();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pontosPageRefreshNotifier.removeListener(_onRefreshNotified);
    super.dispose();
  }

  void _onRefreshNotified() {
    debugPrint('🔄 PontosPagina: Notificação de refresh recebida');
    _loadTransacoes();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Recarrega quando o app volta ao foreground
      _refreshIfNeeded();
    }
  }

  /// Método público para forçar refresh dos dados
  void refresh() {
    debugPrint('🔄 PontosPagina: refresh() chamado explicitamente');
    _loadTransacoes();
  }

  /// Verifica se precisa recarregar (última carga foi há mais de 30 segundos)
  void _refreshIfNeeded() {
    if (_lastLoadTime == null ||
        DateTime.now().difference(_lastLoadTime!).inSeconds > 30) {
      debugPrint(
          '🔄 PontosPagina: Recarregando dados (última carga há mais de 30s)');
      _loadTransacoes();
    }
  }

  Future<void> _loadTransacoes() async {
    debugPrint('');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('💰 INICIANDO CARREGAMENTO DE TRANSAÇÕES');
    debugPrint('═══════════════════════════════════════════');

    setState(() {
      _isLoading = true;
    });

    try {
      debugPrint('🔧 Criando serviços...');
      final authService = AuthService(http.Client());
      final transacoesService = TransacoesService(http.Client(), authService);
      debugPrint('✅ Serviços criados');

      // Determina o tipo de filtro baseado no filtro selecionado
      String? tipoFiltro;
      if (_selectedFilter == 'Ganhos') {
        tipoFiltro = 'ganho';
      } else if (_selectedFilter == 'Gastos') {
        tipoFiltro = 'gasto';
      }

      final response = await transacoesService.getTransacoes(
        pagina: 1,
        porPagina: 100, // Busca mais itens para não precisar paginar
        tipo: tipoFiltro,
      );

      if (response != null && response['success'] == true) {
        final data = response['data'] as Map<String, dynamic>;
        final transacoes = data['transacoes'] as List? ?? [];

        debugPrint('📊 Processando ${transacoes.length} transações...');

        // Converte as transações para o formato esperado pela UI
        _transactions = transacoes
            .map((tx) {
              try {
                final tipo = tx['tipo'] as String? ?? 'ganho';
                final valor = tx['valor'] as int? ?? 0;
                final moeda = tx['moeda'] as String? ??
                    'estrela'; // 'estrela' ou 'diamante'

                return {
                  'title': tx['titulo'] as String? ?? 'Sem título',
                  'category': tx['categoria'] as String? ?? 'Outros',
                  'points': tipo == 'ganho' ? '+ $valor' : '- $valor',
                  'type': tipo,
                  'pointsColor': tipo == 'ganho'
                      ? const Color(0xFF00B37E)
                      : const Color(0xFFE1261C),
                  'iconType': moeda, // 'estrela' ou 'diamante'
                  'date': tx['data_formatada'] as String? ??
                      _formatDate(tx['data'] as String? ?? ''),
                };
              } catch (e) {
                debugPrint('⚠️  Erro ao processar transação: $e');
                debugPrint('   Dados da transação: $tx');
                return null;
              }
            })
            .where((tx) => tx != null)
            .cast<Map<String, dynamic>>()
            .toList();

        debugPrint(
            '✅ ${_transactions.length} transações processadas com sucesso!');
        _lastLoadTime = DateTime.now();
      } else {
        debugPrint('⚠️  Resposta inválida ou sem sucesso');
        if (response != null) {
          debugPrint('   Success: ${response['success']}');
          debugPrint('   Data: ${response['data']}');
        } else {
          debugPrint('   Response é null');
        }
        _lastLoadTime = DateTime.now();
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Erro ao carregar transações: $e');
      debugPrint('🔍 Stack Trace: $stackTrace');
      _lastLoadTime = DateTime.now();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        debugPrint('═══════════════════════════════════════════');
        debugPrint('✅ Carregamento finalizado');
        debugPrint('═══════════════════════════════════════════');
      }
    }
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      final months = [
        'Jan',
        'Fev',
        'Mar',
        'Abr',
        'Mai',
        'Jun',
        'Jul',
        'Ago',
        'Set',
        'Out',
        'Nov',
        'Dez'
      ];
      return '${date.day} ${months[date.month - 1]} ${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  List<Map<String, dynamic>> get filteredTransactions {
    // Se o filtro já foi aplicado na API, retorna direto
    if (_selectedFilter == 'Todos') {
      return _transactions;
    }
    // Caso contrário, filtra localmente (fallback)
    return _transactions.where((transaction) {
      if (_selectedFilter == 'Ganhos') return transaction['type'] == 'ganho';
      if (_selectedFilter == 'Gastos') return transaction['type'] == 'gasto';
      return true;
    }).toList();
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
                    const SizedBox(width: 12),
                    const UserLevelDisplay(),
                    const Spacer(),
                    Row(
                      children: const [
                        UserPointsDisplay(
                          textColor: Color(0xFF333333),
                        ),
                      ],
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
                          widget.onNavigate?.call(4);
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
                    'Meus Pontos',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF333333),
                    ),
                  ),
                ],
              ),
            ),
            // Filtros
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterButton('Todos', _selectedFilter == 'Todos'),
                    _buildFilterButton('Ganhos', _selectedFilter == 'Ganhos'),
                    _buildFilterButton('Gastos', _selectedFilter == 'Gastos'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Lista de transações
            Expanded(
              child: _isLoading
                  ? const VerticalListSkeleton(itemCount: 5, itemHeight: 80)
                  : filteredTransactions.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.account_balance_wallet_outlined,
                                size: 64,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Nenhuma transação encontrada',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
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
                                  children: filteredTransactions
                                      .map(
                                        (transaction) =>
                                            _buildExchangeItemPoints(
                                          transaction['title'],
                                          transaction['category'],
                                          transaction['points'],
                                          transaction['pointsColor'],
                                          transaction['iconType'],
                                          transaction['date'],
                                        ),
                                      )
                                      .toList(),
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

  Widget _buildFilterButton(String text, bool isSelected) {
    return Container(
      margin: const EdgeInsets.only(right: 10),
      child: TextButton(
        onPressed: () {
          setState(() {
            _selectedFilter = text;
          });
          // Recarrega as transações com o novo filtro
          _loadTransacoes();
        },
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
            color: isSelected ? Colors.grey[800] : Colors.grey[600],
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildExchangeItemPoints(
    String title,
    String category,
    String points,
    Color pointsColor,
    String iconType, // 'diamante' ou 'estrela'
    String date,
  ) {
    // Ajusta as cores: estrela (ouro) = amarela, diamante = cinza
    final iconBackgroundColor = iconType == 'estrela'
        ? const Color(0xFFFFE395) // Amarela para ouro/estrela
        : Colors.grey[300]!; // Cinza para diamante

    return Container(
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
        children: [
          // Ícone circular
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBackgroundColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Image(
                image: AssetImage(
                  iconType == 'estrela'
                      ? 'assets/images/estela.png'
                      : 'assets/images/diamante.png',
                ),
                width: 24,
                height: 24,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Título e categoria
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  category,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    color: Color(0xFF666666),
                  ),
                ),
              ],
            ),
          ),
          // Pontos e data
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                points,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: pointsColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                date,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
