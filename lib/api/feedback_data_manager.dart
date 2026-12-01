import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FeedbackDataManager {
  static const String _feedbackUuidsKey = 'feedback_uuids';
  static const String _feedbackDataKey = 'feedback_data';
  static const String _firstFeedbackUuidKey = 'first_feedback_uuid';

  /// Salva UUIDs dos feedbacks (simula o script do Postman)
  static Future<void> saveFeedbackUuids(List<String> uuids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_feedbackUuidsKey, uuids);

      // Salva o UUID do primeiro feedback (como no script do Postman)
      if (uuids.isNotEmpty) {
        await prefs.setString(_firstFeedbackUuidKey, uuids.first);
        debugPrint('🎯 FEEDBACK-UUID salvo (primeiro): ${uuids.first}');
      }

      debugPrint('💾 ${uuids.length} UUIDs de feedbacks salvos');
    } catch (e) {
      debugPrint('❌ Erro ao salvar UUIDs dos feedbacks: $e');
    }
  }

  /// Salva dados completos dos feedbacks
  static Future<void> saveFeedbackData(
      List<Map<String, dynamic>> feedbackData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = json.encode(feedbackData);
      await prefs.setString(_feedbackDataKey, jsonString);

      debugPrint(
          '💾 Dados completos de ${feedbackData.length} feedbacks salvos');
    } catch (e) {
      debugPrint('❌ Erro ao salvar dados dos feedbacks: $e');
    }
  }

  /// Obtém UUID do primeiro feedback (como no Postman)
  static Future<String?> getFirstFeedbackUuid() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uuid = prefs.getString(_firstFeedbackUuidKey);
      debugPrint('🔍 UUID do primeiro feedback encontrado: $uuid');
      return uuid;
    } catch (e) {
      debugPrint('❌ Erro ao obter UUID do primeiro feedback: $e');
      return null;
    }
  }

  /// Obtém todos os UUIDs dos feedbacks
  static Future<List<String>> getAllFeedbackUuids() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uuids = prefs.getStringList(_feedbackUuidsKey) ?? [];
      debugPrint('🔍 ${uuids.length} UUIDs de feedbacks encontrados');
      return uuids;
    } catch (e) {
      debugPrint('❌ Erro ao obter UUIDs dos feedbacks: $e');
      return [];
    }
  }

  /// Obtém dados completos dos feedbacks
  static Future<List<Map<String, dynamic>>> getFeedbackData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_feedbackDataKey);

      if (jsonString != null) {
        final List<dynamic> decoded = json.decode(jsonString);
        final feedbackData =
            decoded.map((item) => item as Map<String, dynamic>).toList();
        debugPrint(
            '🔍 ${feedbackData.length} feedbacks encontrados nos dados salvos');
        return feedbackData;
      }

      debugPrint('🔍 Nenhum dado de feedback encontrado');
      return [];
    } catch (e) {
      debugPrint('❌ Erro ao obter dados dos feedbacks: $e');
      return [];
    }
  }

  /// Obtém dados de um feedback específico pelo UUID
  static Future<Map<String, dynamic>?> getFeedbackByUuid(String uuid) async {
    try {
      final allData = await getFeedbackData();

      for (final feedback in allData) {
        if (feedback['uuid'] == uuid) {
          debugPrint('🎯 Feedback encontrado pelo UUID: $uuid');
          return feedback;
        }
      }

      debugPrint('❌ Feedback não encontrado com UUID: $uuid');
      return null;
    } catch (e) {
      debugPrint('❌ Erro ao buscar feedback por UUID: $e');
      return null;
    }
  }

  /// Limpa todos os dados dos feedbacks
  static Future<void> clearFeedbackData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_feedbackUuidsKey);
      await prefs.remove(_feedbackDataKey);
      await prefs.remove(_firstFeedbackUuidKey);

      debugPrint('🗑️ Todos os dados de feedbacks foram limpos');
    } catch (e) {
      debugPrint('❌ Erro ao limpar dados dos feedbacks: $e');
    }
  }

  /// Log detalhado dos dados salvos
  static Future<void> logSavedData() async {
    try {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📊 DADOS DE FEEDBACKS SALVOS');
      debugPrint('═══════════════════════════════════════════');

      final firstUuid = await getFirstFeedbackUuid();
      final allUuids = await getAllFeedbackUuids();
      final allData = await getFeedbackData();

      debugPrint('🎯 UUID do primeiro feedback: $firstUuid');
      debugPrint('📋 Total de UUIDs: ${allUuids.length}');
      debugPrint('📦 Total de dados: ${allData.length}');

      for (int i = 0; i < allUuids.length; i++) {
        debugPrint('   $i: ${allUuids[i]}');
      }

      debugPrint('═══════════════════════════════════════════');
    } catch (e) {
      debugPrint('❌ Erro ao logar dados salvos: $e');
    }
  }
}
