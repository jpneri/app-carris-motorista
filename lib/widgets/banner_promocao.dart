import 'package:flutter/material.dart';

class BannerPromocao extends StatelessWidget {
  final Function(int) onNavigate; // Callback para navegação
  final String? customText; // Texto customizado opcional
  final String? buttonText; // Texto do botão customizado (padrão: 'LOJA')
  final VoidCallback? onCustomTap; // Callback customizado quando fornecido

  const BannerPromocao({
    super.key,
    required this.onNavigate,
    this.customText,
    this.buttonText,
    this.onCustomTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onCustomTap ??
          () => onNavigate(1), // Usa callback customizado ou navega para Loja
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 0),
        decoration: BoxDecoration(
          color: const Color(0xFFFFDD01),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 120,
                decoration: const BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(30),
                    bottomLeft: Radius.circular(30),
                    topRight: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: customText != null
                        ? Text(
                            customText!,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                            ),
                          )
                        : _buildHomeBannerText(),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          buttonText ?? 'LOJA',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: buttonText == 'EXPIRANDO' ? 12 : 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_forward,
                          color: Colors.black,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 120,
              top: -15,
              child: Container(
                width: 35,
                height: 35,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE395),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Center(
                  child: Image(
                    image: AssetImage('assets/images/estela.png'),
                    width: 25,
                    height: 25,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 100,
              bottom: -10,
              child: Container(
                width: 35,
                height: 35,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Center(
                  child: Image(
                    image: AssetImage('assets/images/diamante.png'),
                    width: 25,
                    height: 25,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeBannerText() {
    return RichText(
      text: const TextSpan(
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          height: 1.3,
          fontWeight: FontWeight.w600,
          color: Colors.black,
        ),
        children: [
          TextSpan(text: 'Troque seus pontos por\n'),
          TextSpan(
            text: 'Recompensas na ',
          ),
          TextSpan(
            text: 'Loja!',
            style: TextStyle(
              decoration: TextDecoration.underline,
            ),
          ),
        ],
      ),
    );
  }
}
