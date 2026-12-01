import 'package:flutter/material.dart';

/// Widget de skeleton com animação shimmer
class SkeletonLoader extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius? borderRadius;
  final Color? baseColor;
  final Color? highlightColor;

  const SkeletonLoader({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius,
    this.baseColor,
    this.highlightColor,
  });

  @override
  State<SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<SkeletonLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();

    _animation = Tween<double>(begin: -2.0, end: 2.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.baseColor ?? const Color(0xFFE0E0E0);
    final highlightColor = widget.highlightColor ?? const Color(0xFFF5F5F5);

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius ?? BorderRadius.circular(12),
            gradient: LinearGradient(
              begin: Alignment(_animation.value - 1, 0),
              end: Alignment(_animation.value, 0),
              colors: [
                baseColor,
                highlightColor,
                baseColor,
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton para card de curso/interação
class CourseCardSkeleton extends StatelessWidget {
  const CourseCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      height: 140,
      margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xFFF4F4F4),
      ),
      child: Stack(
        children: [
          // Skeleton para pontos (canto superior direito)
          Positioned(
            top: 12,
            right: 12,
            child: SkeletonLoader(
              width: 60,
              height: 24,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          // Skeleton para título (parte inferior)
          Positioned(
            bottom: 50,
            left: 12,
            right: 12,
            child: SkeletonLoader(
              width: double.infinity,
              height: 16,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Positioned(
            bottom: 30,
            left: 12,
            right: 12,
            child: SkeletonLoader(
              width: 100,
              height: 16,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          // Skeleton para badge de duração (parte inferior)
          Positioned(
            bottom: 12,
            left: 12,
            child: SkeletonLoader(
              width: 80,
              height: 24,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ],
      ),
    );
  }
}

/// Skeleton para lista horizontal de cards
class HorizontalSkeletonList extends StatelessWidget {
  final int itemCount;
  final double itemWidth;
  final double itemHeight;

  const HorizontalSkeletonList({
    super.key,
    this.itemCount = 5,
    this.itemWidth = 160,
    this.itemHeight = 140,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: itemHeight,
      child: ListView.builder(
        padding: const EdgeInsets.only(left: 16, right: 6),
        scrollDirection: Axis.horizontal,
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return CourseCardSkeleton();
        },
      ),
    );
  }
}

/// Skeleton para grid de cards (2 colunas)
class GridSkeletonList extends StatelessWidget {
  final int itemCount;
  final double crossAxisSpacing;
  final double mainAxisSpacing;

  const GridSkeletonList({
    super.key,
    this.itemCount = 6,
    this.crossAxisSpacing = 16,
    this.mainAxisSpacing = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.75,
          crossAxisSpacing: crossAxisSpacing,
          mainAxisSpacing: mainAxisSpacing,
        ),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return _GridCardSkeleton();
        },
      ),
    );
  }
}

/// Skeleton para card de grid
class _GridCardSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: const Color(0xFFF4F4F4),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Stack(
        children: [
          // Pontos no canto superior direito
          Positioned(
            top: 8,
            right: 8,
            child: SkeletonLoader(
              width: 60,
              height: 24,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          // Conteúdo principal
          Column(
                children: [
              const SizedBox(height: 40),
              // Área da imagem
              SizedBox(
                height: 100,
                child: Center(
                    child: SkeletonLoader(
                    width: 80,
                    height: 80,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ),
              // Linha divisória
              Container(
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Color.fromARGB(255, 212, 212, 212),
                      width: 1,
                    ),
                  ),
                ),
              ),
              // Área de texto
              Expanded(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                  // Título
                  SkeletonLoader(
                    width: double.infinity,
                    height: 14,
                    borderRadius: BorderRadius.circular(4),
                  ),
                      const SizedBox(height: 4),
                      // Subtítulo
                  SkeletonLoader(
                    width: 100,
                        height: 12,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Skeleton para lista vertical de itens
class VerticalListSkeleton extends StatelessWidget {
  final int itemCount;
  final double itemHeight;
  final bool shrinkWrap;

  const VerticalListSkeleton({
    super.key,
    this.itemCount = 5,
    this.itemHeight = 80,
    this.shrinkWrap = false,
  });

  @override
  Widget build(BuildContext context) {
    if (shrinkWrap) {
      // Para uso dentro de SingleChildScrollView ou RefreshIndicator
      // Usa ListView com shrinkWrap para evitar overflow
      return ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: index < itemCount - 1 ? 12 : 0,
            ),
            child: _VerticalListItemSkeleton(height: itemHeight),
          );
        },
      );
    } else {
      // Para uso dentro de Expanded ou como widget principal
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: index < itemCount - 1 ? 12 : 0,
            ),
            child: _VerticalListItemSkeleton(height: itemHeight),
          );
        },
      );
    }
  }
}

/// Skeleton para item de lista vertical
class _VerticalListItemSkeleton extends StatelessWidget {
  final double height;

  const _VerticalListItemSkeleton({required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Ícone/Imagem
          SkeletonLoader(
            width: 48,
            height: 48,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(width: 16),
          // Conteúdo
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SkeletonLoader(
                  width: double.infinity,
                  height: 16,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 8),
                SkeletonLoader(
                  width: 150,
                  height: 12,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
          // Trailing
          SkeletonLoader(
            width: 60,
            height: 20,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }
}

/// Skeleton para tela completa (full screen)
class FullScreenSkeleton extends StatelessWidget {
  const FullScreenSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                SkeletonLoader(
                  width: 40,
                  height: 40,
                  borderRadius: BorderRadius.circular(20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: SkeletonLoader(
                    width: double.infinity,
                    height: 24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            // Título
            SkeletonLoader(
              width: 200,
              height: 32,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 16),
            SkeletonLoader(
              width: 150,
              height: 16,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 32),
            // Conteúdo
            ...List.generate(
                3,
                (index) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: SkeletonLoader(
                        width: double.infinity,
                        height: 100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    )),
          ],
        ),
      ),
    );
  }
}

/// Skeleton para card de interação horizontal (usado em interactions_page)
class InteractionCardSkeleton extends StatelessWidget {
  const InteractionCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      height: 160,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            // Badge e pontos (topo)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SkeletonLoader(
                  width: 60,
                  height: 24,
                  borderRadius: BorderRadius.circular(16),
                ),
                SkeletonLoader(
                  width: 55,
                  height: 24,
                  borderRadius: BorderRadius.circular(16),
                ),
              ],
            ),
            const Spacer(),
                // Título
                SkeletonLoader(
                  width: double.infinity,
              height: 16,
                  borderRadius: BorderRadius.circular(4),
                ),
            const SizedBox(height: 6),
            // Subtítulo
                SkeletonLoader(
                  width: 100,
              height: 13,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
      ),
    );
  }
}

/// Skeleton para lista horizontal de interações
class HorizontalInteractionSkeletonList extends StatelessWidget {
  final int itemCount;

  const HorizontalInteractionSkeletonList({
    super.key,
    this.itemCount = 5,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 180,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return InteractionCardSkeleton();
        },
      ),
    );
  }
}

/// Skeleton para card de produto recomendado (horizontal)
class RecommendedProductSkeleton extends StatelessWidget {
  const RecommendedProductSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 15),
          // Imagem
          SkeletonLoader(
            width: double.infinity,
            height: 50,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(15),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Título
                SkeletonLoader(
                  width: double.infinity,
                  height: 16,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 4),
                // Subtítulo
                SkeletonLoader(
                  width: 120,
                  height: 12,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 8),
                // Pontos
                Center(
                  child: SkeletonLoader(
                    width: 80,
                    height: 24,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Skeleton para lista horizontal de produtos recomendados
class HorizontalRecommendedProductSkeletonList extends StatelessWidget {
  final int itemCount;

  const HorizontalRecommendedProductSkeletonList({
    super.key,
    this.itemCount = 3,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(
          itemCount,
          (index) => const RecommendedProductSkeleton(),
        ),
      ),
    );
  }
}

/// Skeleton para botão de filtro/categoria
class FilterButtonSkeleton extends StatelessWidget {
  const FilterButtonSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 10),
      child: SkeletonLoader(
        width: 100,
        height: 34,
        borderRadius: BorderRadius.circular(20),
      ),
    );
  }
}

/// Skeleton para lista horizontal de filtros/categorias
class HorizontalFilterSkeletonList extends StatelessWidget {
  final int itemCount;

  const HorizontalFilterSkeletonList({
    super.key,
    this.itemCount = 5,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: List.generate(
          itemCount,
          (index) => const FilterButtonSkeleton(),
        ),
      ),
    );
  }
}

/// Skeleton para detalhes do produto
class ProductDetailSkeleton extends StatelessWidget {
  const ProductDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Barra superior
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Align(
                alignment: Alignment.centerRight,
                child: SkeletonLoader(
                  width: 80,
                  height: 24,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            // Imagem
            Container(
              width: double.infinity,
              height: 160,
              margin: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              child: SkeletonLoader(
                width: double.infinity,
                height: double.infinity,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            // Tags
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                children: [
                  SkeletonLoader(
                    width: 80,
                    height: 28,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  SkeletonLoader(
                    width: 100,
                    height: 28,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ],
              ),
            ),
            // Título e subtítulo
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonLoader(
                    width: double.infinity,
                    height: 24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 8),
                  SkeletonLoader(
                    width: 200,
                    height: 14,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
            // Descrição
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonLoader(
                    width: 100,
                    height: 16,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 8),
                  SkeletonLoader(
                    width: double.infinity,
                    height: 14,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 4),
                  SkeletonLoader(
                    width: double.infinity,
                    height: 14,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 4),
                  SkeletonLoader(
                    width: 250,
                    height: 14,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
            // Instruções
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonLoader(
                    width: 100,
                    height: 16,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 8),
                  SkeletonLoader(
                    width: double.infinity,
                    height: 14,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 4),
                  SkeletonLoader(
                    width: double.infinity,
                    height: 14,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 4),
                  SkeletonLoader(
                    width: 200,
                    height: 14,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
            // Botão
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: SkeletonLoader(
                width: double.infinity,
                height: 48,
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }
}
