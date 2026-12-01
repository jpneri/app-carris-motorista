import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;

class ExchangeService {
  static const String _exchangesKey = 'user_exchanges';

  static String _determineCategory(String title) {
    final normalizedTitle = title.toLowerCase().trim();

    // Lista de palavras-chave para cada categoria
    const servicosKeywords = [
      'aula',
      'consulta',
      'atendimento',
      'serviço',
      'massagem',
      'terapia',
      'tratamento',
      'manutenção',
      'limpeza',
      'assistência',
      'spa'
    ];

    const experienciasKeywords = [
      'passeio',
      'tour',
      'visita',
      'experiência',
      'aventura',
      'workshop',
      'curso',
      'evento',
      'ingresso',
      'acesso'
    ];

    // Verifica se o título contém alguma das palavras-chave
    for (final keyword in servicosKeywords) {
      if (normalizedTitle.contains(keyword)) {
        developer.log(
            'Categoria determinada como Serviços pela palavra-chave: $keyword');
        return 'Serviços';
      }
    }

    for (final keyword in experienciasKeywords) {
      if (normalizedTitle.contains(keyword)) {
        developer.log(
            'Categoria determinada como Experiências pela palavra-chave: $keyword');
        return 'Experiências';
      }
    }

    developer.log('Nenhuma palavra-chave encontrada, definindo como Produtos');
    return 'Produtos';
  }

  static Future<List<Map<String, dynamic>>> getExchanges() async {
    final prefs = await SharedPreferences.getInstance();
    final String? exchangesJson = prefs.getString(_exchangesKey);

    if (exchangesJson == null) {
      developer.log('Nenhuma troca encontrada no SharedPreferences');
      return [];
    }

    List<dynamic> decodedList = jsonDecode(exchangesJson);
    developer.log('Trocas carregadas: ${decodedList.length}');

    // Verifica se precisa corrigir as categorias
    bool needsUpdate = false;
    final correctedList = decodedList.map((item) {
      if (item is Map<String, dynamic> && item.containsKey('title')) {
        final correctCategory = _determineCategory(item['title'].toString());
        if (item['category'] != correctCategory) {
          needsUpdate = true;
          developer.log(
              'Corrigindo categoria de "${item['title']}" de ${item['category']} para $correctCategory');
          return {...item, 'category': correctCategory};
        }
      }
      return item;
    }).toList();

    // Se alguma categoria foi corrigida, salva as alterações
    if (needsUpdate) {
      developer.log('Atualizando categorias no SharedPreferences');
      await prefs.setString(_exchangesKey, jsonEncode(correctedList));
      developer.log('Categorias atualizadas com sucesso');
    }

    return List<Map<String, dynamic>>.from(correctedList);
  }

  static Future<void> addExchange(Map<String, dynamic> product) async {
    developer.log('Iniciando salvamento da troca: ${product['title']}');
    developer.log('Tipo do produto recebido: ${product['type']}');

    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> currentExchanges = await getExchanges();

    // Determina a categoria baseada no título do produto
    final title = product['title'].toString();
    final category = _determineCategory(title);

    developer.log('Categoria determinada: $category para o título: $title');

    // Adiciona a data da troca, status inicial e categoria
    final newExchange = {
      'title': title,
      'category': category,
      'status': 'Pendente',
      'description': 'Breve instrução',
      'exchangeDate': DateTime.now().toIso8601String(),
      'points': product['points'],
      'type': product['type'],
      'image': product['image'],
    };

    developer.log('Nova troca estruturada: $newExchange');
    currentExchanges.add(newExchange);

    final jsonString = jsonEncode(currentExchanges);
    await prefs.setString(_exchangesKey, jsonString);
    developer.log(
        'Troca salva com sucesso. Total de trocas: ${currentExchanges.length}');
  }

  static Future<void> deleteExchange(String title, String exchangeDate) async {
    developer.log('Tentando excluir troca: $title (Data: $exchangeDate)');

    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> currentExchanges = await getExchanges();

    final initialLength = currentExchanges.length;
    currentExchanges.removeWhere((exchange) =>
        exchange['title'] == title && exchange['exchangeDate'] == exchangeDate);

    if (currentExchanges.length < initialLength) {
      await prefs.setString(_exchangesKey, jsonEncode(currentExchanges));
      developer.log('Troca excluída com sucesso');
    } else {
      developer.log('Troca não encontrada para exclusão');
    }
  }
}
