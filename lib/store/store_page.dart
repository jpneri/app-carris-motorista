import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/banner_promocao.dart';
import '../widgets/user_greeting.dart';
import '../widgets/skeleton_loader.dart';
import '../pages/product_detail_page.dart';
import '../api/recompensa_service.dart';
import '../api/auth_service.dart';
import '../services/global_refresh_service.dart';

// ValueNotifier para notificar quando a página Loja deve recarregar
final ValueNotifier<bool> lojaPageRefreshNotifier = ValueNotifier<bool>(false);

class LojaPagina extends StatefulWidget {
  final Function(int)? onNavigate;
  const LojaPagina({super.key, this.onNavigate});

  @override
  State<LojaPagina> createState() => _LojaPaginaState();

  /// Método estático para forçar refresh da página Loja
  static void refresh() {
    lojaPageRefreshNotifier.value = !lojaPageRefreshNotifier.value;
  }
}

class _LojaPaginaState extends State<LojaPagina>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _searchBarAnimation;
  bool _isSearchActive = false;
  bool _isFilterActive = false;
  String _selectedFilter = 'Todos';
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  List<Map<String, dynamic>> filteredProducts = [];
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> categorias = [];
  List<Map<String, dynamic>> filtrosEspeciais = [];
  Map<String, int> categoriaIdMap = {}; // Mapeia nome da categoria para ID
  Map<String, String> filtroEspecialMap =
      {}; // Mapeia nome do filtro para ID da API

  /// Retorna dias_restantes do produto
  /// Verifica em api_data['dias_restantes'] (listagem) ou api_data['produto']['dias_restantes'] (detalhes)
  int? _getDiasRestantesFromApiData(Map<String, dynamic>? apiData) {
    if (apiData == null) return null;

    // Primeiro verifica diretamente em api_data (vem da listagem)
    var diasRaw = apiData['dias_restantes'];
    if (diasRaw != null) {
      final dias = int.tryParse(diasRaw.toString());
      if (dias != null) return dias;
    }

    // Se não encontrou, verifica em api_data['produto'] (vem dos detalhes)
    final produto = apiData['produto'] as Map<String, dynamic>?;
    if (produto != null) {
      diasRaw = produto['dias_restantes'];
      if (diasRaw != null) {
        final dias = int.tryParse(diasRaw.toString());
        if (dias != null) return dias;
      }
    }

    return null;
  }

  // Estados de loading
  bool _isLoadingProdutos = true;
  bool _isLoadingCategorias = true;

  @override
  void initState() {
    super.initState();
    // Escuta notificações de refresh
    lojaPageRefreshNotifier.addListener(_onRefreshNotified);
    _loadData();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _searchBarAnimation = Tween<double>(
      begin: 210,
      end: 70,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));

    _searchFocusNode.addListener(() {
      if (_searchFocusNode.hasFocus) {
        setState(() {
          _isSearchActive = true;
          _isFilterActive = false;
          _selectedFilter =
              'Todos'; // Mantém "Todos" selecionado quando pesquisa está ativa
          filteredProducts =
              List.from(products); // Cria uma nova lista com todos os produtos
          _searchController.clear();
        });
        _animationController.forward();
        _filterProducts(''); // Força a atualização da lista
      }
    });
  }

  @override
  void dispose() {
    lojaPageRefreshNotifier.removeListener(_onRefreshNotified);
    _animationController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onRefreshNotified() {
    debugPrint('🔄 Loja: Notificação de refresh recebida');
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoadingProdutos = true;
      _isLoadingCategorias = true;
    });

    // Atualiza pontos e notificações
    await _updatePointsAndNotifications();

    // Primeiro carrega categorias e filtros
    await _loadCategorias();

    // Depois carrega TODOS os produtos (sem filtro) para verificar quais filtros especiais devem aparecer
    // O parâmetro atualizarFiltrosEspeciais=true faz com que os filtros sejam atualizados dinamicamente
    await _loadProdutos(atualizarFiltrosEspeciais: true);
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
    try {
      final authService = AuthService(http.Client());
      final recompensaService = RecompensaService(http.Client(), authService);

      final data = await recompensaService.getCategorias();

      if (data != null) {
        final categoriasList = data['categorias'] as List<dynamic>? ?? [];
        final filtrosEspeciaisList =
            data['filtros_especiais'] as List<dynamic>? ?? [];

        setState(() {
          categorias =
              categoriasList.map((c) => c as Map<String, dynamic>).toList();

          // Armazena TODOS os filtros especiais da API (antes de filtrar)
          final todosFiltrosEspeciais = filtrosEspeciaisList
              .map((f) => f as Map<String, dynamic>)
              .toList();

          // Inicialmente mostra todos os filtros (serão filtrados depois quando produtos carregarem)
          filtrosEspeciais = todosFiltrosEspeciais;

          // Criar mapa de nome para ID das categorias
          categoriaIdMap = {};
          for (var cat in categorias) {
            categoriaIdMap[cat['nome']] = cat['id'] as int;
          }

          // Criar mapa de nome para ID dos filtros especiais (para TODOS os filtros)
          filtroEspecialMap = {};
          for (var filtro in todosFiltrosEspeciais) {
            filtroEspecialMap[filtro['nome']] = filtro['id'] as String;
          }

          _isLoadingCategorias = false;
        });
      } else {
        setState(() {
          _isLoadingCategorias = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar categorias: $e');
      setState(() {
        _isLoadingCategorias = false;
      });
    }
  }

  Future<void> _loadProdutos(
      {int? categoriaId,
      String? filtro,
      bool atualizarFiltrosEspeciais = false}) async {
    try {
      final authService = AuthService(http.Client());
      final recompensaService = RecompensaService(http.Client(), authService);

      debugPrint('🛒 Carregando produtos...');
      debugPrint('   Categoria ID: $categoriaId');
      debugPrint('   Filtro: $filtro');
      debugPrint('   Atualizar filtros especiais: $atualizarFiltrosEspeciais');

      final produtosApi = await recompensaService.getRecompensas(
        categoriaId: categoriaId,
        filtro: filtro,
      );

      debugPrint('✅ ${produtosApi.length} produtos recebidos da API');

      setState(() {
        // Converter produtos da API para formato do app
        products = produtosApi
            .map((p) => RecompensaService.convertApiProductToAppFormat(p))
            .toList();

        // Debug: verifica se dias_restantes está presente
        for (var product in products) {
          final apiData = product['api_data'] as Map<String, dynamic>?;
          if (apiData != null) {
            final diasRestantes = apiData['dias_restantes'];
            final titulo = product['title'];
            if (diasRestantes != null) {
              final dias = int.tryParse(diasRestantes.toString()) ?? 0;
              if (dias > 0 && dias <= 30) {
                debugPrint(
                    '🔴 Produto $titulo: dias_restantes = $dias (EXPIRANDO!)');
              } else {
                debugPrint('📦 Produto $titulo: dias_restantes = $dias');
              }
            } else {
              debugPrint('⚠️ Produto $titulo: dias_restantes = NULL');
            }
          }
        }

        filteredProducts = List.from(products);
        _isLoadingProdutos = false;
      });

      debugPrint('📦 Total de produtos convertidos: ${products.length}');
      debugPrint(
          '📦 Produtos recomendados: ${_getRecommendedProducts().length}');

      // Atualiza filtros especiais apenas se solicitado (quando carrega todos os produtos)
      if (atualizarFiltrosEspeciais) {
        _updateFiltrosEspeciaisDisponiveis();
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar produtos: $e');
      setState(() {
        _isLoadingProdutos = false;
      });
    }
  }

  /// Atualiza quais filtros especiais devem ser exibidos baseado nos produtos disponíveis
  /// Esta função verifica dinamicamente se há produtos que correspondem a cada filtro
  void _updateFiltrosEspeciaisDisponiveis() async {
    // Se não há produtos carregados ainda, não faz nada
    if (products.isEmpty) return;

    // Verifica se há produtos expirando (dias_restantes <= 30 dias)
    bool temProdutosExpirando = products.any((product) {
      final apiData = product['api_data'] as Map<String, dynamic>?;
      if (apiData == null) return false;

      final diasRestantes = _getDiasRestantesFromApiData(apiData);
      final isExpirando =
          diasRestantes != null && diasRestantes > 0 && diasRestantes <= 30;

      if (isExpirando) {
        debugPrint(
            '🔴 Produto EXPIRANDO: ${product['title']} - dias_restantes: $diasRestantes');
      }

      return isExpirando;
    });

    // Verifica se há produtos com desconto
    bool temProdutosComDesconto = products.any((product) {
      final pontos = product['points'] as Map<String, dynamic>?;
      return pontos?['hasDiscount'] == true;
    });

    // Verifica se há produtos recomendados
    bool temProdutosRecomendados = products.any((product) {
      final apiData = product['api_data'] as Map<String, dynamic>?;
      return apiData?['recomendado'] == true;
    });

    debugPrint('🔍 Verificação de filtros especiais:');
    debugPrint('   Expirando: $temProdutosExpirando');
    debugPrint('   Desconto: $temProdutosComDesconto');
    debugPrint('   Recomendados: $temProdutosRecomendados');
    debugPrint(
        '   filtrosEspeciais antes: ${filtrosEspeciais.map((f) => f['nome']).toList()}');

    setState(() {
      // Cria nova lista de filtros especiais baseada nos produtos disponíveis
      List<Map<String, dynamic>> novosFiltros = [];

      // Adiciona filtro "Expirando" se houver produtos expirando
      if (temProdutosExpirando) {
        novosFiltros.add({
          'id': 'expirando',
          'nome': 'Expirando',
          'tipo': 'filtro_temporal',
        });
      }

      // Adiciona filtro "Desconto" se houver produtos com desconto
      if (temProdutosComDesconto) {
        novosFiltros.add({
          'id': 'desconto',
          'nome': 'Desconto',
          'tipo': 'filtro_promocional',
        });
      }

      // Adiciona filtro "Recomendados" se houver produtos recomendados
      if (temProdutosRecomendados) {
        novosFiltros.add({
          'id': 'recomendados',
          'nome': 'Recomendados',
          'tipo': 'filtro_recomendacao',
        });
      }

      filtrosEspeciais = novosFiltros;
      debugPrint(
          '   filtrosEspeciais depois: ${filtrosEspeciais.map((f) => f['nome']).toList()}');
    });
  }

  void _filterProducts(String query) {
    setState(() {
      // Se "Todos" estiver selecionado, mostra todos os produtos
      if (_selectedFilter == 'Todos' && !_isFilterActive) {
        if (query.isEmpty) {
          filteredProducts = products;
        } else {
          // Pesquisa local em todos os produtos
          filteredProducts = products
              .where((product) =>
                  product['title']
                      .toString()
                      .toLowerCase()
                      .contains(query.toLowerCase()) ||
                  product['categoria']
                      .toString()
                      .toLowerCase()
                      .contains(query.toLowerCase()))
              .toList();
        }
      } else if (query.isEmpty && !_isFilterActive) {
        filteredProducts = products;
      } else if (_isFilterActive) {
        // Filtros especiais são aplicados localmente
        switch (_selectedFilter) {
          case 'Expirando':
            debugPrint('🔴 Aplicando filtro EXPIRANDO...');
            filteredProducts = products.where((product) {
              final apiData = product['api_data'] as Map<String, dynamic>?;
              if (apiData == null) {
                debugPrint('   ❌ ${product['title']}: api_data é null');
                return false;
              }

              final diasRestantes = _getDiasRestantesFromApiData(apiData);
              final isExpirando = diasRestantes != null &&
                  diasRestantes > 0 &&
                  diasRestantes <= 30;
              debugPrint(
                  '   ${isExpirando ? "✅" : "❌"} ${product['title']}: dias_restantes = $diasRestantes');
              return isExpirando;
            }).toList();
            debugPrint('🔴 Produtos filtrados: ${filteredProducts.length}');
            break;
          case 'Desconto':
            filteredProducts = products
                .where((product) => product['points']['hasDiscount'] == true)
                .toList();
            break;
          case 'Recomendados':
            // Filtrar produtos recomendados (se a API retornar esse campo)
            filteredProducts = products.where((product) {
              final apiData = product['api_data'] as Map<String, dynamic>?;
              return apiData?['recomendado'] == true;
            }).toList();
            break;
          case 'Produtos':
          case 'Serviços':
          case 'Experiências':
            filteredProducts = products
                .where((product) => product['categoria'] == _selectedFilter)
                .toList();
            break;
          default:
            filteredProducts = products;
        }
      } else {
        // Pesquisa local
        filteredProducts = products
            .where((product) =>
                product['title']
                    .toString()
                    .toLowerCase()
                    .contains(query.toLowerCase()) ||
                product['categoria']
                    .toString()
                    .toLowerCase()
                    .contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  void _activateFilter(String filter) {
    setState(() {
      // Se for "Todos", desativa todos os filtros e mostra todos os produtos
      if (filter == 'Todos') {
        _isFilterActive = false;
        _isSearchActive = false;
        _selectedFilter = 'Todos';
        _searchController.clear();
        _searchFocusNode.unfocus();
        _animationController.reverse();
        // Recarrega todos os produtos e atualiza filtros especiais
        _loadProdutos(atualizarFiltrosEspeciais: true);
        return;
      }

      if (_selectedFilter == filter && _isFilterActive) {
        // Se clicar no mesmo filtro que já está ativo, desativa
        _isFilterActive = false;
        _isSearchActive = false;
        _searchController.clear();
        _searchFocusNode.unfocus();
        _animationController.reverse();
        // Recarrega todos os produtos e atualiza filtros especiais
        _loadProdutos(atualizarFiltrosEspeciais: true);
      } else {
        // Ativa o novo filtro
        _isFilterActive = true;
        _isSearchActive = true;
        _selectedFilter = filter;
        _searchController.clear();
        _searchFocusNode.unfocus();
        _animationController.forward();

        // Determina se precisa buscar da API ou filtrar localmente
        int? categoriaId;

        // Filtros especiais locais (não buscam da API)
        final filtrosLocais = ['Expirando', 'Desconto', 'Recomendados'];

        if (filtrosLocais.contains(filter)) {
          // Filtros especiais são aplicados localmente
          debugPrint('🔍 Filtro local: $filter');
          _filterProducts('');
        }
        // Verifica se é uma categoria
        else if (categoriaIdMap.containsKey(filter)) {
          categoriaId = categoriaIdMap[filter];
          debugPrint('🔍 Filtro por categoria: $filter (ID: $categoriaId)');
          setState(() {
            _isLoadingProdutos = true;
          });
          _loadProdutos(categoriaId: categoriaId);
        } else {
          // Filtro desconhecido, aplica localmente
          debugPrint('🔍 Filtro desconhecido: $filter');
          _filterProducts('');
        }
      }
    });
  }

  void _closeSearch() {
    _searchFocusNode.unfocus();
    setState(() {
      _isSearchActive = false;
      _isFilterActive = false;
      _selectedFilter = 'Todos'; // Reseta para "Todos" quando fecha a pesquisa
      _searchController.clear();
    });
    _animationController.reverse();
    _filterProducts('');
  }

  void _showProductDetail(Map<String, dynamic> product) async {
    debugPrint('🔍 _showProductDetail chamado');
    debugPrint('   product.id: ${product['id']}');
    debugPrint('   product.title: ${product['title']}');
    debugPrint(
        '   product.api_data: ${product['api_data'] != null ? 'presente' : 'null'}');

    // Busca os detalhes completos da API antes de mostrar
    final productId = int.tryParse(product['id']?.toString() ?? '');
    Map<String, dynamic> productToShow = Map.from(product);

    if (productId != null) {
      debugPrint('   Buscando detalhes do produto ID: $productId');
      try {
        final authService = AuthService(http.Client());
        final recompensaService = RecompensaService(http.Client(), authService);
        final detalhes =
            await recompensaService.getRecompensaDetalhes(productId);

        if (detalhes != null && detalhes['produto'] != null) {
          final produtoDetalhes = detalhes['produto'] as Map<String, dynamic>;
          debugPrint(
              '📦 Produto detalhes - descricao: ${produtoDetalhes['descricao']}');
          debugPrint(
              '📦 Produto detalhes - instrucoes: ${produtoDetalhes['instrucoes']}');
          debugPrint(
              '📦 Produto detalhes - dias_restantes: ${produtoDetalhes['dias_restantes']}');
          // Converte o produto para o formato do app
          productToShow =
              RecompensaService.convertApiProductToAppFormat(produtoDetalhes);
          // IMPORTANTE: Salva api_data com os dados do produto para acesso direto
          // Isso permite que _isExpirando e _getDescricao funcionem corretamente
          productToShow['api_data'] = produtoDetalhes;
          debugPrint('✅ Dados do produto salvos em api_data');
          debugPrint('   dias_restantes: ${produtoDetalhes['dias_restantes']}');
          debugPrint('   descricao: ${produtoDetalhes['descricao']}');
          debugPrint('   instrucoes: ${produtoDetalhes['instrucoes']}');
          debugPrint(
              '   productToShow[api_data] é igual a produtoDetalhes? ${identical(productToShow['api_data'], produtoDetalhes)}');
        }
      } catch (e) {
        debugPrint('❌ Erro ao buscar detalhes do produto: $e');
        // Continua com os dados que já tem
      }
    } else {
      debugPrint('⚠️ productId é null - não é possível buscar detalhes');
    }

    debugPrint(
        '📋 productToShow.api_data: ${productToShow['api_data'] != null ? 'presente' : 'null'}');
    if (productToShow['api_data'] != null) {
      final apiData = productToShow['api_data'] as Map<String, dynamic>;
      debugPrint('   api_data.dias_restantes: ${apiData['dias_restantes']}');
    }

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Indicador de arraste
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 8, bottom: 8),
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEEEEE),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Conteúdo rolável
            Expanded(
              child: ProductDetailPage(
                product: productToShow,
                scrollController: ScrollController(),
                onNavigate: widget.onNavigate,
              ),
            ),
          ],
        ),
      ),
    );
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
        child: Stack(
          children: [
            Column(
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
                if (!_isSearchActive)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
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
                if (!_isSearchActive)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(
                        top: 5, left: 20, right: 20, bottom: 40),
                    color: const Color(0xFFF4F4F4),
                    child: const Text(
                      'Aproveite seus pontos e boas trocas!',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 26,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                    ),
                  ),

                // Barra de pesquisa e filtros quando ativos
                if (_isSearchActive || _isFilterActive)
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    color: Colors.white,
                    child: Column(
                      children: [
                        const SizedBox(height: 55),
                        // Filtros (vindos da API)
                        _isLoadingCategorias
                            ? const HorizontalFilterSkeletonList(itemCount: 5)
                            : SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Row(
                                  children: [
                                    // Botão "Todos" sempre no início
                                    _buildFilterButton(
                                      'Todos',
                                      _selectedFilter == 'Todos' ||
                                          (!_isFilterActive &&
                                              _selectedFilter.isEmpty),
                                    ),
                                    // Categorias da API
                                    ...categorias
                                        .map((categoria) => _buildFilterButton(
                                              categoria['nome'] as String,
                                              _selectedFilter ==
                                                  categoria['nome'] as String,
                                            )),
                                    // Filtros especiais da API
                                    ...filtrosEspeciais
                                        .map((filtro) => _buildFilterButton(
                                              filtro['nome'] as String,
                                              _selectedFilter ==
                                                  filtro['nome'] as String,
                                            )),
                                  ],
                                ),
                              ),
                        const SizedBox(height: 12), // Reduzido de 16 para 12
                      ],
                    ),
                  ),

                // Conteúdo principal
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      debugPrint('🔄 Pull-to-refresh acionado na Loja!');
                      // Define estados de loading para mostrar skeletons ANTES de carregar
                      if (mounted) {
                        setState(() {
                          _isLoadingProdutos = true;
                          _isLoadingCategorias = true;
                        });
                      }
                      // Aguarda um frame para garantir que o setState foi aplicado
                      await Future.microtask(() {});
                      // Atualiza dados do usuário (pontos e progresso)
                      final authService = AuthService(http.Client());
                      await authService.refreshUserData();
                      if (mounted) {
                        setState(() {});
                      }
                      await _loadData();
                    },
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(
                        top: _isSearchActive || _isFilterActive ? 0 : 45,
                        left: 16,
                        right: 16,
                        bottom: 20,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!_isSearchActive && !_isFilterActive) ...[
                            // Botões com rolagem horizontal (vindos da API)
                            _isLoadingCategorias
                                ? const HorizontalFilterSkeletonList(
                                    itemCount: 5)
                                : SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        // Botão "Todos" sempre no início
                                        _buildFilterButton(
                                          'Todos',
                                          _selectedFilter == 'Todos' ||
                                              (!_isFilterActive &&
                                                  _selectedFilter.isEmpty),
                                        ),
                                        // Categorias da API
                                        ...categorias.map((categoria) =>
                                            _buildFilterButton(
                                              categoria['nome'] as String,
                                              _selectedFilter ==
                                                  categoria['nome'] as String,
                                            )),
                                        // Filtros especiais da API
                                        ...filtrosEspeciais
                                            .map((filtro) => _buildFilterButton(
                                                  filtro['nome'] as String,
                                                  _selectedFilter ==
                                                      filtro['nome'] as String,
                                                )),
                                      ],
                                    ),
                                  ),
                            const SizedBox(height: 25),
                            // Título da seção
                            Row(
                              children: const [
                                Text(
                                  'Recomendados ',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF333333),
                                  ),
                                ),
                                Text(
                                  '💛',
                                  style: TextStyle(
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ],

                          // Cards com rolagem horizontal
                          if (!_isSearchActive && !_isFilterActive)
                            _isLoadingProdutos
                                ? const HorizontalRecommendedProductSkeletonList(
                                    itemCount: 3)
                                : _getRecommendedProducts().isEmpty
                                    ? const Padding(
                                        padding: EdgeInsets.all(16),
                                        child: Text(
                                          'Nenhum produto recomendado disponível',
                                          style: TextStyle(
                                            color: Colors.black54,
                                            fontSize: 14,
                                          ),
                                        ),
                                      )
                                    : SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: Row(
                                          children: _getRecommendedProducts()
                                              .take(5) // Mostra até 5 itens
                                              .map((product) =>
                                                  _buildRecommendedCard(
                                                      product))
                                              .toList(),
                                        ),
                                      ),

                          const SizedBox(height: 0),
                          if (!_isSearchActive &&
                              !_isFilterActive &&
                              widget.onNavigate != null) ...[
                            const SizedBox(height: 20),
                            BannerPromocao(
                              onNavigate: widget.onNavigate!,
                              customText:
                                  'Aproveite descontos nas\nbilhetes próximos a expirar!',
                              buttonText: 'EXPIRANDO',
                              onCustomTap: () {
                                _activateFilter('Expirando');
                              },
                            ),
                          ],

                          // Grid de produtos (apenas para pesquisa e filtros)
                          if (_isSearchActive || _isFilterActive)
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (_searchController.text.isNotEmpty)
                                    const Text(
                                      'Resultados da busca',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF333333),
                                      ),
                                    ),
                                  _isLoadingProdutos
                                      ? const GridSkeletonList(itemCount: 6)
                                      : filteredProducts.isEmpty
                                          ? const Padding(
                                              padding: EdgeInsets.all(16),
                                              child: Text(
                                                'Nenhum produto encontrado',
                                                style: TextStyle(
                                                  color: Colors.black54,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            )
                                          : GridView.builder(
                                              shrinkWrap: true,
                                              physics:
                                                  const NeverScrollableScrollPhysics(),
                                              gridDelegate:
                                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                                crossAxisCount: 2,
                                                childAspectRatio: 0.75,
                                                crossAxisSpacing: 16,
                                                mainAxisSpacing: 16,
                                              ),
                                              itemCount:
                                                  filteredProducts.length,
                                              itemBuilder: (context, index) {
                                                final product =
                                                    filteredProducts[index];
                                                return _buildSearchResultCard(
                                                  product,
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

            // Campo de busca animado
            AnimatedBuilder(
              animation: _searchBarAnimation,
              builder: (context, child) {
                return Positioned(
                  top: _searchBarAnimation.value + (_isSearchActive ? 25 : 0),
                  left: _isSearchActive ? 10 : 40,
                  right: _isSearchActive ? 10 : 40,
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          spreadRadius: 0,
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      decoration: InputDecoration(
                        hintText: 'Pesquise aqui...',
                        hintStyle: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 16,
                          fontFamily: 'Inter',
                        ),
                        prefixIcon: _isSearchActive
                            ? IconButton(
                                icon: const Icon(Icons.arrow_back),
                                onPressed: _closeSearch,
                              )
                            : null,
                        suffixIcon: Container(
                          margin: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: GestureDetector(
                            onTap: () {
                              if (_searchController.text.isNotEmpty) {
                                setState(() {
                                  _searchController.clear();
                                  filteredProducts = products;
                                });
                              }
                            },
                            child: Icon(
                              _searchController.text.isNotEmpty
                                  ? Icons.close
                                  : Icons.search,
                              color: Colors.black54,
                              size: 20,
                            ),
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 15,
                        ),
                      ),
                      onChanged: (value) {
                        _filterProducts(value);
                      },
                    ),
                  ),
                );
              },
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
        onPressed: () => _activateFilter(text),
        style: TextButton.styleFrom(
          backgroundColor: isSelected ? const Color(0xFFFFDD01) : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: isSelected ? Colors.transparent : Colors.grey[300]!,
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

  List<Map<String, dynamic>> _getRecommendedProducts() {
    // Se não há produtos carregados, retorna vazio
    if (products.isEmpty) {
      debugPrint('⚠️ Nenhum produto disponível para recomendados');
      return [];
    }

    // Primeiro tenta buscar produtos marcados como recomendados
    final produtosRecomendados = products.where((product) {
      final apiData = product['api_data'] as Map<String, dynamic>?;
      return apiData?['recomendado'] == true;
    }).toList();

    debugPrint(
        '🔍 Produtos com flag recomendado: ${produtosRecomendados.length}');

    // Se houver produtos recomendados, retorna até 5 deles
    if (produtosRecomendados.isNotEmpty) {
      debugPrint(
          '✅ Retornando ${produtosRecomendados.take(5).length} produtos recomendados');
      return produtosRecomendados.take(5).toList();
    }

    // Se não houver produtos recomendados, retorna 5 itens aleatórios de todos os produtos
    debugPrint(
        '🎲 Nenhum produto recomendado encontrado, retornando 5 aleatórios');
    final produtosAleatorios = List<Map<String, dynamic>>.from(products);
    produtosAleatorios.shuffle(); // Embaralha a lista
    final resultado = produtosAleatorios.take(5).toList();
    debugPrint('✅ Retornando ${resultado.length} produtos aleatórios');
    return resultado;
  }

  Widget _buildRecommendedCard(Map<String, dynamic> product) {
    final title = product['title'] as String? ?? '';
    final type = product['type'] as String? ?? '';
    final pointsData = product['points'] as Map<String, dynamic>? ?? {};
    final imageUrl = product['image'] as String? ?? '';
    final estrela = product['coin'] as String? ?? 'assets/images/estela.png';
    final isNetworkImage = imageUrl.startsWith('http');

    return GestureDetector(
      onTap: () {
        // Passa o produto completo para mostrar detalhes
        _showProductDetail(product);
      },
      child: Container(
        width: 170,
        height: 190,
        margin: const EdgeInsets.only(right: 15),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F4F4),
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              spreadRadius: 0,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Imagem de fundo cobrindo todo o card
            ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: isNetworkImage
                  ? Image.network(
                      imageUrl,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: const Color(0xFFF4F4F4),
                          child: const Center(
                            child: Icon(Icons.image_not_supported,
                                color: Colors.grey),
                          ),
                        );
                      },
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          color: const Color(0xFFF4F4F4),
                          child: const Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black26,
                            ),
                          ),
                        );
                      },
                    )
                  : Image.asset(
                      imageUrl,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: const Color(0xFFF4F4F4),
                          child: const Center(
                            child: Icon(Icons.image_not_supported,
                                color: Colors.grey),
                          ),
                        );
                      },
                    ),
            ),
            // Gradiente escuro na parte inferior
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.7),
                    ],
                    stops: const [0.5, 1.0],
                  ),
                ),
              ),
            ),
            // Ícone de moeda no canto superior direito
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image(
                      image: AssetImage(estrela),
                      width: 16,
                      height: 16,
                    ),
                    const SizedBox(width: 4),
                    if (pointsData['hasDiscount'] == true) ...[
                      Text(
                        pointsData['originalValue']?.toString() ?? '0',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF666666),
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        pointsData['value']?.toString() ?? '0',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.red,
                        ),
                      ),
                    ] else
                      Text(
                        pointsData['value']?.toString() ?? '0',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF333333),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // Conteúdo no rodapé
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontFamily: 'Inter',
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      type,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.9),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

  Widget _buildSearchResultCard(Map<String, dynamic> product) {
    final title = product['title'] as String? ?? '';
    final type = product['type'] as String? ?? '';
    final pointsData = product['points'] as Map<String, dynamic>? ?? {};
    final imageUrl = product['image'] as String? ?? '';
    final estrela = product['coin'] as String? ?? 'assets/images/estela.png';

    return GestureDetector(
      onTap: () {
        // Passa o produto completo para mostrar detalhes
        _showProductDetail(product);
      },
      child: Container(
        height: 220,
        decoration: BoxDecoration(
          color: const Color(0xFFF4F4F4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Imagem de fundo cobrindo todo o card
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: imageUrl.startsWith('http')
                  ? Image.network(
                      imageUrl,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: const Color(0xFFF4F4F4),
                          child: const Center(
                            child: Icon(Icons.image_not_supported,
                                color: Colors.grey),
                          ),
                        );
                      },
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          color: const Color(0xFFF4F4F4),
                          child: const Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black26,
                            ),
                          ),
                        );
                      },
                    )
                  : Image.asset(
                      imageUrl,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: const Color(0xFFF4F4F4),
                          child: const Center(
                            child: Icon(Icons.image_not_supported,
                                color: Colors.grey),
                          ),
                        );
                      },
                    ),
            ),
            // Gradiente escuro na parte inferior
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.7),
                    ],
                    stops: const [0.5, 1.0],
                  ),
                ),
              ),
            ),
            // Ícone de pontos no canto superior direito
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      estrela,
                      width: 16,
                      height: 16,
                    ),
                    const SizedBox(width: 4),
                    if (pointsData['hasDiscount'] == true) ...[
                      Text(
                        pointsData['originalValue']?.toString() ?? '0',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF666666),
                          decoration: TextDecoration.lineThrough,
                          fontFamily: 'Inter',
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        pointsData['value']?.toString() ?? '0',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.red,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ] else
                      Text(
                        pointsData['value']?.toString() ?? '0',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF333333),
                          fontFamily: 'Inter',
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // Conteúdo no rodapé
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontFamily: 'Inter',
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      type,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.9),
                        fontFamily: 'Inter',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
