import 'dart:math';
import 'package:flutter/material.dart';

/// Widget global para animações GIF que resolve problemas de cache
///
/// Este widget garante que a animação GIF sempre execute do início ao fim,
/// evitando problemas de cache do Flutter que fazem as animações ficarem travadas.
class AnimatedGifWidget extends StatefulWidget {
  /// Caminho para o arquivo GIF
  final String gifPath;

  /// Como a imagem deve se ajustar ao espaço disponível
  final BoxFit fit;

  /// Largura da imagem (opcional)
  final double? width;

  /// Altura da imagem (opcional)
  final double? height;

  /// Chave personalizada para o widget (opcional)
  final String? customKey;

  /// Se deve usar timestamp único (padrão: true)
  final bool useUniqueTimestamp;

  const AnimatedGifWidget({
    super.key,
    required this.gifPath,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.customKey,
    this.useUniqueTimestamp = true,
  });

  @override
  State<AnimatedGifWidget> createState() => _AnimatedGifWidgetState();
}

class _AnimatedGifWidgetState extends State<AnimatedGifWidget> {
  late final String _uniqueKey;
  late final String _gifPathWithCacheBuster;

  @override
  void initState() {
    super.initState();

    // Gera uma chave única com números aleatórios para forçar o reload
    if (widget.useUniqueTimestamp) {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final random = Random().nextInt(999999);
      final customKey = widget.customKey ?? 'gif';
      _uniqueKey = '${customKey}_${timestamp}_$random';

      // NÃO adiciona parâmetros ao caminho do asset (causa problemas)
      _gifPathWithCacheBuster = widget.gifPath;

      // Log detalhado para debug
      debugPrint('🎬 ===== GIF EXECUTADO =====');
      debugPrint('📁 Caminho original: ${widget.gifPath}');
      debugPrint('🔑 Chave única: $_uniqueKey');
      debugPrint('⏰ Timestamp: $timestamp');
      debugPrint('🎲 Número aleatório: $random');
      debugPrint('🏷️ Chave personalizada: $customKey');
      debugPrint('===============================');
    } else {
      _uniqueKey = widget.customKey ?? 'gif_static';
      _gifPathWithCacheBuster = widget.gifPath;
      debugPrint('🔒 GIF executado em modo estático (sem cache busting)');
    }

    // Limpa cache de imagens antes de carregar
    _clearImageCache();
  }

  /// Limpa o cache de imagens do Flutter sem afetar SharedPreferences
  Future<void> _clearImageCache() async {
    try {
      // Limpa apenas o cache específico desta imagem
      PaintingBinding.instance.imageCache.evict(AssetImage(widget.gifPath));
      debugPrint('🧹 Cache específico do GIF limpo');
    } catch (e) {
      debugPrint('Erro ao limpar cache específico: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    debugPrint('🏗️ Construindo widget GIF com chave: $_uniqueKey');

    return Image.asset(
      _gifPathWithCacheBuster,
      fit: widget.fit,
      width: widget.width,
      height: widget.height,
      // Usa uma chave única com números aleatórios para forçar o reload
      key: ValueKey(_uniqueKey),
      // Callback quando a imagem é carregada com sucesso
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (frame != null) {
          debugPrint('✅ GIF carregado com sucesso! Frame: $frame');
        }
        return child;
      },
      // Configurações adicionais para garantir que a animação funcione
      errorBuilder: (context, error, stackTrace) {
        debugPrint('❌ ERRO ao carregar GIF: $error');
        debugPrint('📍 StackTrace: $stackTrace');
        // Fallback caso o GIF não carregue
        return Container(
          width: widget.width,
          height: widget.height,
          color: Colors.grey[300],
          child: const Icon(
            Icons.error_outline,
            color: Colors.grey,
            size: 48,
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    debugPrint('🗑️ Disposando widget GIF com chave: $_uniqueKey');
    // Limpa cache quando o widget é destruído
    _clearImageCache();
    debugPrint('🧹 Widget GIF destruído e cache limpo');
    super.dispose();
  }
}

/// Widget específico para GIFs de confete/celebração
class ConfettiGifWidget extends StatelessWidget {
  /// Se deve mostrar o confete (padrão: true)
  final bool showConfetti;

  /// Caminho personalizado para o GIF (opcional)
  final String? customGifPath;

  const ConfettiGifWidget({
    super.key,
    this.showConfetti = true,
    this.customGifPath,
  });

  @override
  Widget build(BuildContext context) {
    if (!showConfetti) {
      return const SizedBox.shrink();
    }

    return Positioned.fill(
      child: AnimatedGifWidget(
        gifPath: customGifPath ?? 'assets/images/animacao.gif',
        fit: BoxFit.cover,
        customKey: 'confetti',
        useUniqueTimestamp: true,
      ),
    );
  }
}

/// Widget para GIFs de fundo em páginas de sucesso
class SuccessBackgroundGif extends StatelessWidget {
  /// Caminho personalizado para o GIF (opcional)
  final String? customGifPath;

  /// Cor de fundo caso o GIF falhe
  final Color backgroundColor;

  const SuccessBackgroundGif({
    super.key,
    this.customGifPath,
    this.backgroundColor = const Color(0xFFFFD600),
  });

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: AnimatedGifWidget(
        gifPath: customGifPath ?? 'assets/images/animacao.gif',
        fit: BoxFit.cover,
        customKey: 'success_background',
        useUniqueTimestamp: true,
      ),
    );
  }
}

/// Classe utilitária para gerenciamento avançado de cache de GIFs
class GifCacheManager {
  static final GifCacheManager _instance = GifCacheManager._internal();
  factory GifCacheManager() => _instance;
  GifCacheManager._internal();

  /// Limpa todo o cache de imagens do Flutter
  static Future<void> clearImageCache() async {
    try {
      debugPrint('🧹 Iniciando limpeza de cache de imagens...');

      // Limpa cache de imagens
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();

      // Força limpeza de memória
      await Future.delayed(const Duration(milliseconds: 50));

      debugPrint('✅ Cache de imagens limpo com sucesso');
    } catch (e) {
      debugPrint('❌ Erro ao limpar cache: $e');
    }
  }

  /// Gera uma chave única com timestamp e números aleatórios
  static String generateUniqueKey(String baseKey) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = Random().nextInt(999999);
    final key = '${baseKey}_${timestamp}_$random';

    debugPrint('🔑 Chave gerada: $key');
    debugPrint('   📅 Timestamp: $timestamp');
    debugPrint('   🎲 Random: $random');

    return key;
  }

  /// Gera um caminho com cache busting
  static String generateCacheBustedPath(String originalPath) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = Random().nextInt(999999);
    final microTimestamp = DateTime.now().microsecondsSinceEpoch;
    final path = '$originalPath?v=$timestamp&r=$random&t=$microTimestamp';

    debugPrint('🛠️ Caminho com cache busting gerado:');
    debugPrint('   📁 Original: $originalPath');
    debugPrint('   🆕 Novo: $path');
    debugPrint('   📅 v: $timestamp');
    debugPrint('   🎲 r: $random');
    debugPrint('   ⏱️ t: $microTimestamp');

    return path;
  }

  /// Força reload de um GIF específico
  static Future<void> forceReloadGif(String gifPath) async {
    debugPrint('🔄 Forçando reload do GIF: $gifPath');
    await clearImageCache();
    debugPrint('✨ Reload concluído para: $gifPath');
  }
}
