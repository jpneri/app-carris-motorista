import 'package:flutter/material.dart';
import '../utils/text_formatter.dart';

/// Widget que renderiza texto formatado com suporte a bullet points
/// 
/// Este widget processa texto que pode conter bullet points Unicode (\u2022)
/// e formata corretamente, agrupando os bullets e evitando quebras desnecessárias.
class FormattedTextWidget extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign textAlign;
  final int? maxLines;
  final TextOverflow overflow;

  const FormattedTextWidget({
    Key? key,
    required this.text,
    this.style,
    this.textAlign = TextAlign.start,
    this.maxLines,
    this.overflow = TextOverflow.ellipsis,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Formata o texto usando o TextFormatter
    final formattedText = TextFormatter.formatText(text);

    // Se o texto contém bullet points, renderiza com formatação especial
    if (formattedText.contains('•') || 
        formattedText.contains('\u2022') ||
        formattedText.contains('-') ||
        RegExp(r'^\d+[.)]', multiLine: true).hasMatch(formattedText)) {
      return _buildBulletList(formattedText);
    }

    // Caso contrário, renderiza como texto normal
    return Text(
      formattedText,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  /// Constrói uma lista formatada com bullet points
  Widget _buildBulletList(String formattedText) {
    final lines = formattedText.split('\n');
    final widgets = <Widget>[];

    for (final line in lines) {
      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 8));
        continue;
      }

      // Verifica se é uma linha com bullet point
      if (line.trim().startsWith('•') ||
          line.trim().startsWith('\u2022') ||
          line.trim().startsWith('-') ||
          line.trim().startsWith('*') ||
          RegExp(r'^\d+[.)]').hasMatch(line.trim())) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Bullet point
                Padding(
                  padding: const EdgeInsets.only(right: 8, top: 2),
                  child: Text(
                    '•',
                    style: style?.copyWith(
                      fontWeight: FontWeight.bold,
                    ) ?? const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                // Texto do bullet
                Expanded(
                  child: Text(
                    line.trim().replaceFirst(RegExp(r'^[•\u2022\-\*]|\d+[.)]\s*'), ''),
                    style: style,
                    textAlign: textAlign,
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        // Linha normal de texto
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              line,
              style: style,
              textAlign: textAlign,
            ),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: textAlign == TextAlign.center
          ? CrossAxisAlignment.center
          : textAlign == TextAlign.right
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
      children: widgets,
    );
  }
}
