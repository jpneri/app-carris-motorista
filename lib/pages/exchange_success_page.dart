import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'my_exchanges_page.dart';
import '../api/auth_service.dart';
import '../services/global_refresh_service.dart';
import 'dart:developer' as developer;

class ExchangeSuccessPage extends StatefulWidget {
  final Map<String, dynamic> product;
  final Function(int)? onNavigate;

  const ExchangeSuccessPage({
    super.key,
    required this.product,
    this.onNavigate,
  });

  @override
  State<ExchangeSuccessPage> createState() => _ExchangeSuccessPageState();
}

class _ExchangeSuccessPageState extends State<ExchangeSuccessPage> {
  late final String _selectedGifPath;

  @override
  void initState() {
    super.initState();
    final timestamp = DateTime.now().millisecondsSinceEpoch;

    // Atualiza os pontos do usuário (ouro/diamante) quando a tela amarela aparece
    _updateUserPoints();

    // Lista de GIFs com nomes diferentes (mesmo arquivo, nomes diferentes)
    final List<String> gifPaths = [
      'assets/images/animacao.gif',
      'assets/images/animacao1.gif',
      'assets/images/animacao2.gif',
      'assets/images/animacao3.gif',
      'assets/images/animacao4.gif',
    ];

    // Limpa TODO o cache de imagens antes de selecionar
    debugPrint('🧹 Limpando cache completo de imagens...');
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    // Limpa cache específico de cada GIF
    for (var path in gifPaths) {
      PaintingBinding.instance.imageCache.evict(AssetImage(path));
      debugPrint('🗑️ Cache limpo para: $path');
    }

    // Seleciona um GIF aleatório
    final random = Random().nextInt(gifPaths.length);
    _selectedGifPath = gifPaths[random];

    // Extrai apenas o nome do arquivo
    final gifFileName = _selectedGifPath.split('/').last;

    debugPrint('═══════════════════════════════════════════');
    debugPrint('🚀 Página ExchangeSuccessPage aberta!');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('📂 Caminho completo: $_selectedGifPath');
    debugPrint('📄 Nome do arquivo: $gifFileName');
    debugPrint('🎲 Índice selecionado: $random de ${gifPaths.length}');
    debugPrint('⏰ Timestamp: $timestamp');
    debugPrint('🎨 Cor de fundo: Amarelo (0xFFFFC107)');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('✨ EXECUTANDO: $gifFileName');
    debugPrint('═══════════════════════════════════════════');
  }

  /// Atualiza os pontos do usuário (ouro, diamante e pontuação geral)
  /// Chama GET /api/auth/me para buscar dados atualizados do servidor
  /// Sempre chamado quando a tela amarela de sucesso é exibida
  Future<void> _updateUserPoints() async {
    try {
      developer.log('🔄 Atualizando pontos do usuário após troca...');
      // Atualiza dados do usuário via GET /api/auth/me
      // Isso busca: ouro, diamante, pontuacao, nivel
      final authService = AuthService(http.Client());
      await authService.refreshUserData();

      // Aguarda um pequeno delay para garantir que os dados foram salvos
      await Future.delayed(const Duration(milliseconds: 300));

      // Notifica atualização de pontos e notificações para todos os widgets
      GlobalRefreshService.refreshPointsAndNotifications();
      developer.log('✅ Pontos do usuário atualizados com sucesso');
    } catch (e) {
      developer.log('❌ Erro ao atualizar pontos do usuário: $e');
      // Silenciosamente ignora erros para não interromper a experiência do usuário
    }
  }

  @override
  void dispose() {
    // Restaura a barra de status padrão quando sair da página
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Configura a cor dos ícones do sistema
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFFFC107),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFFFC107),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFFFC107),
      body: Stack(
        children: [
          // GIF de animação cobrindo toda a tela (versão com múltiplos GIFs)
          Positioned.fill(
            child: Image.asset(
              _selectedGifPath,
              fit: BoxFit.cover,
              // Usa timestamp único para evitar cache
              key: ValueKey(
                  'exchange_success_${DateTime.now().millisecondsSinceEpoch}'),
              // Callbacks para debug
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (frame != null) {
                  if (frame == 0) {
                    final gifFileName = _selectedGifPath.split('/').last;
                    debugPrint('🎬 INICIANDO ANIMAÇÃO: $gifFileName');
                    debugPrint('✅ Frame: $frame');
                  } else {
                    debugPrint('✅ Frame: $frame');
                  }
                }
                return child;
              },
              errorBuilder: (context, error, stackTrace) {
                debugPrint('❌ ERRO ao carregar GIF: $_selectedGifPath');
                debugPrint('❌ Erro: $error');
                // Fallback - tenta outro GIF
                return Image.asset(
                  'assets/images/animacao.gif',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    debugPrint('❌ ERRO no GIF de fallback também!');
                    return Container(
                      color: Colors.yellow[200],
                      child: const Center(
                        child: Text(
                          'GIF não encontrado',
                          style: TextStyle(color: Colors.black),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          // Conteúdo sobreposto
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
              child: Column(
                children: [
                  // Botão fechar
                  Align(
                    alignment: Alignment.topRight,
                    child: GestureDetector(
                      onTap: () {
                        // Fecha todas as telas e volta para a loja
                        Navigator.of(context)
                            .popUntil((route) => route.isFirst);
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFF000000),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const Spacer(),

                  // Ícone placeholder
                  Image.asset(
                    'assets/images/Group.png',
                    width: 120,
                    height: 120,
                  ),

                  const SizedBox(height: 32),

                  // Título
                  const Text(
                    'A sua troca foi solicitada e será confirmada por um supervisor.',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      color: Color(0xFF000000),
                      fontSize: 37,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Texto descritivo
                  Text.rich(
                    TextSpan(
                      text: 'Após validação, o estado da troca será atualizado para ',
                      style: const TextStyle(
                        color: Color(0xFF000000),
                        fontSize: 14,
                        height: 1.5,
                      ),
                      children: [
                        const TextSpan(
                          text: 'Confirmada',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const TextSpan(
                          text: '. De seguida, irá receber uma notificação com os próximos passos.',
                        ),
                      ],
                    ),
                    textAlign: TextAlign.left,
                  ),

                  const Spacer(),

                  // Botão fechar
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        // Fecha todas as telas e volta para a loja
                        Navigator.of(context)
                            .popUntil((route) => route.isFirst);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF000000),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: const Text(
                        'Fechar',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Link para Minhas Trocas
                  GestureDetector(
                    onTap: () {
                      if (widget.onNavigate != null) {
                        // Fecha todas as telas até a primeira (MainNavigation)
                        Navigator.of(context)
                            .popUntil((route) => route.isFirst);
                        // Navega para Minhas Trocas (índice 9)
                        widget.onNavigate!(9);
                      } else {
                        // Se não tiver onNavigate, navega diretamente para a página
                        Navigator.of(context).popUntil((route) => route.isFirst);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const MyExchangesPage(),
                          ),
                        );
                      }
                    },
                    child: RichText(
                      text: TextSpan(
                        text: 'Aceder às ',
                        style: const TextStyle(
                          color: Color(0xFF000000),
                          fontSize: 14,
                        ),
                        children: [
                          TextSpan(
                            text: 'Minhas Trocas',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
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
    );
  }
}
