import 'package:flutter/material.dart';
import 'confirm_exchange_page.dart';

class ProductDetailPage extends StatelessWidget {
  final Map<String, dynamic> product;
  final ScrollController scrollController;
  final Function(int)? onNavigate;

  const ProductDetailPage({
    super.key,
    required this.product,
    required this.scrollController,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: scrollController,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Imagem grande no topo com ícone de moeda sobreposto
            Container(
              height: 300,
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Imagem de fundo full screen
                  product['image'].toString().startsWith('http')
                      ? Image.network(
                          product['image'],
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: const Color(0xFFF0F0F0),
                              child: const Center(
                                child: Icon(Icons.shopping_bag,
                                    size: 64, color: Color(0xFFCCCCCC)),
                              ),
                            );
                          },
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Container(
                              color: const Color(0xFFF0F0F0),
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            );
                          },
                        )
                      : Image.asset(
                          product['image'],
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: const Color(0xFFF0F0F0),
                              child: const Center(
                                child: Icon(Icons.shopping_bag,
                                    size: 64, color: Color(0xFFCCCCCC)),
                              ),
                            );
                          },
                        ),
                  // Gradiente escuro na parte inferior
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 100,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.6),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Ícone de moeda sobreposto no canto superior direito
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 10,
                    right: 20,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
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
                        children: [
                          Image.asset(
                            product['coin'],
                            width: 24,
                            height: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            product['points']['value'],
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                              color: Color(0xFF222222),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Tags
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'PRODUTO',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (_isExpirando(product))
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'EXPIRANDO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (product['points']['hasDiscount'] == true)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'DESCONTO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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
                  Text(
                    product['title'],
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product['type'],
                    style: TextStyle(
                      fontSize: 14,
                      color: product['type'].toString().contains('dias')
                          ? Colors.red
                          : Colors.grey[600],
                    ),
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
                  const Text(
                    'Descrição',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _getDescricao(product),
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.black54,
                    ),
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
                  const Text(
                    'Instruções',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _getInstrucoes(product),
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ),

            // Botão Trocar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ConfirmExchangePage(
                          product: product,
                          currentBalance: 0, // Valor não utilizado, ConfirmExchangePage busca do SharedPreferences
                          onNavigate: onNavigate,
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text(
                    'Trocar',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),

            // Espaçamento configurável abaixo do botão
            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }

  String _getDescricao(Map<String, dynamic> product) {
    debugPrint('🔍 _getDescricao chamado');
    debugPrint('   product keys: ${product.keys.toList()}');
    
    final apiData = product['api_data'] as Map<String, dynamic>?;
    if (apiData != null) {
      debugPrint('   api_data keys: ${apiData.keys.toList()}');
      final descricao = apiData['descricao'];
      debugPrint('   descricao: $descricao');
      if (descricao != null && descricao.toString().trim().isNotEmpty) {
        return descricao.toString();
      }
    } else {
      debugPrint('   api_data é NULL!');
    }
    return 'Sem descrição disponível.';
  }

  String _getInstrucoes(Map<String, dynamic> product) {
    debugPrint('🔍 _getInstrucoes chamado');
    
    final apiData = product['api_data'] as Map<String, dynamic>?;
    if (apiData != null) {
      final instrucoes = apiData['instrucoes'];
      debugPrint('   instrucoes: $instrucoes');
      if (instrucoes != null && instrucoes.toString().trim().isNotEmpty) {
        return instrucoes.toString();
      }
    } else {
      debugPrint('   api_data é NULL!');
    }
    return 'Sem instruções disponíveis.';
  }

  /// Verifica se o produto está expirando (dias_restantes <= 30)
  bool _isExpirando(Map<String, dynamic> product) {
    final apiData = product['api_data'] as Map<String, dynamic>?;
    if (apiData == null) return false;

    // api_data contém diretamente os dados do produto com dias_restantes
    final diasRaw = apiData['dias_restantes'];
    if (diasRaw != null) {
      final dias = int.tryParse(diasRaw.toString()) ?? 0;
      debugPrint('🔍 _isExpirando: dias_restantes = $dias');
      if (dias > 0 && dias <= 30) return true;
    }

    return false;
  }
}
