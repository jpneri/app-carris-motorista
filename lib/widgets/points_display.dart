import 'package:flutter/material.dart';

class PointsDisplay extends StatelessWidget {
  final String estelaValue;
  final String diamanteValue;
  final Color textColor;
  final double iconSize;
  final double fontSize;
  final VoidCallback? onTap;

  const PointsDisplay({
    super.key,
    required this.estelaValue,
    required this.diamanteValue,
    this.textColor = const Color(0xFF333333),
    this.iconSize = 16,
    this.fontSize = 14,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            _buildPointsItem('assets/images/estela.png', estelaValue),
            const SizedBox(width: 8),
            _buildPointsItem('assets/images/diamante.png', diamanteValue),
          ],
        ),
      ),
    );
  }

  Widget _buildPointsItem(String imagePath, String value) {
    return Row(
      children: [
        Image.asset(
          imagePath,
          width: iconSize,
          height: iconSize,
        ),
        const SizedBox(width: 4),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
        ),
      ],
    );
  }
}
