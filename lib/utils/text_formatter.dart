import 'package:flutter/material.dart';

/// Utilitário para formatar texto com bullet points e outras formatações
class TextFormatter {
  /// Formata texto com bullet points, agrupando corretamente e evitando quebras
  /// 
  /// Converte diferentes formatos de bullet points para um formato consistente
  /// e agrupa o texto corretamente, evitando quebras desnecessárias.
  static String formatBulletPoints(String text) {
    if (text.isEmpty) return text;

    // Primeiro, normaliza diferentes tipos de bullet points para um formato consistente
    String normalized = text
        // Converte \u2022 (bullet point Unicode) para um marcador consistente
        .replaceAll('\u2022', '•')
        // Converte outros tipos de bullets
        .replaceAll('\u2023', '•') // triangular bullet
        .replaceAll('\u25E6', '•') // white bullet
        .replaceAll('\u2043', '•') // hyphen bullet
        // Normaliza quebras de linha antes de bullets
        .replaceAll(RegExp(r'\n\s*•'), '\n•')
        .replaceAll(RegExp(r'\r\n\s*•'), '\n•')
        // Remove espaços extras antes de bullets
        .replaceAll(RegExp(r'\s+•'), ' •')
        // Garante que há um espaço após o bullet
        .replaceAllMapped(RegExp(r'•([^\s])'), (match) => '• ${match.group(1)}');

    // Agrupa linhas que começam com bullet points
    final lines = normalized.split('\n');
    final formattedLines = <String>[];
    String? currentBulletGroup;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      
      if (line.isEmpty) {
        // Se há um grupo de bullets em andamento, finaliza ele
        if (currentBulletGroup != null) {
          formattedLines.add(currentBulletGroup);
          currentBulletGroup = null;
        }
        formattedLines.add('');
        continue;
      }

      // Verifica se a linha começa com bullet point
      if (line.startsWith('•') || 
          line.startsWith('-') || 
          line.startsWith('*') ||
          RegExp(r'^\d+[.)]').hasMatch(line)) {
        // Se já há um grupo em andamento, adiciona a esta linha
        if (currentBulletGroup != null) {
          currentBulletGroup = '$currentBulletGroup\n$line';
        } else {
          currentBulletGroup = line;
        }
      } else {
        // Se há um grupo em andamento, finaliza ele antes de adicionar texto normal
        if (currentBulletGroup != null) {
          formattedLines.add(currentBulletGroup);
          currentBulletGroup = null;
        }
        formattedLines.add(line);
      }
    }

    // Adiciona o último grupo se houver
    if (currentBulletGroup != null) {
      formattedLines.add(currentBulletGroup);
    }

    return formattedLines.join('\n');
  }

  /// Formata texto removendo caracteres de escape desnecessários e normalizando
  static String cleanText(String text) {
    if (text.isEmpty) return text;

    return text
        // Remove barras invertidas de escape desnecessárias
        .replaceAll('\\n', '\n')
        .replaceAll('\\r', '\r')
        .replaceAll('\\t', '\t')
        // Normaliza quebras de linha
        .replaceAll(RegExp(r'\r\n'), '\n')
        .replaceAll(RegExp(r'\r'), '\n')
        // Remove espaços extras no início/fim de linhas
        .split('\n')
        .map((line) => line.trim())
        .join('\n')
        // Remove linhas vazias duplicadas (máximo 2 consecutivas)
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  /// Formata texto completo: limpa e formata bullet points
  static String formatText(String text) {
    if (text.isEmpty) return text;
    
    // Primeiro limpa o texto
    String cleaned = cleanText(text);
    
    // Depois formata bullet points
    return formatBulletPoints(cleaned);
  }

  /// Converte texto formatado em uma lista de widgets TextSpan para RichText
  /// Útil para renderizar texto com formatação (negrito, itálico, etc.)
  static List<TextSpan> parseFormattedText(
    String text, {
    TextStyle? baseStyle,
    TextStyle? boldStyle,
    TextStyle? italicStyle,
  }) {
    final spans = <TextSpan>[];
    final defaultStyle = baseStyle ?? const TextStyle();
    final bold = boldStyle ?? defaultStyle.copyWith(fontWeight: FontWeight.bold);
    final italic = italicStyle ?? defaultStyle.copyWith(fontStyle: FontStyle.italic);

    // Regex para encontrar texto em negrito (**texto** ou __texto__)
    final boldRegex = RegExp(r'\*\*(.*?)\*\*|__(.*?)__');
    // Regex para encontrar texto em itálico (*texto* ou _texto_)
    final italicRegex = RegExp(r'\*(.*?)\*|_(.*?)_');

    int lastIndex = 0;
    final matches = <RegExpMatch>[];
    
    // Coleta todos os matches de negrito e itálico
    boldRegex.allMatches(text).forEach((match) {
      matches.add(match);
    });
    italicRegex.allMatches(text).forEach((match) {
      matches.add(match);
    });

    // Ordena matches por posição
    matches.sort((a, b) => a.start.compareTo(b.start));

    for (final match in matches) {
      // Adiciona texto antes do match
      if (match.start > lastIndex) {
        final beforeText = text.substring(lastIndex, match.start);
        if (beforeText.isNotEmpty) {
          spans.add(TextSpan(text: beforeText, style: defaultStyle));
        }
      }

      // Adiciona o texto formatado
      final matchedText = match.group(1) ?? match.group(2) ?? '';
      if (boldRegex.hasMatch(match.group(0) ?? '')) {
        spans.add(TextSpan(text: matchedText, style: bold));
      } else if (italicRegex.hasMatch(match.group(0) ?? '')) {
        spans.add(TextSpan(text: matchedText, style: italic));
      }

      lastIndex = match.end;
    }

    // Adiciona texto restante
    if (lastIndex < text.length) {
      final remainingText = text.substring(lastIndex);
      if (remainingText.isNotEmpty) {
        spans.add(TextSpan(text: remainingText, style: defaultStyle));
      }
    }

    return spans.isEmpty 
        ? [TextSpan(text: text, style: defaultStyle)]
        : spans;
  }
}
