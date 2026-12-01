import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../notifications/notification_preference_catalog.dart';
import 'api_constants.dart';
import 'auth_service.dart';

/// Item devolvido por `GET /api/notificacoes/preferencias`.
class NotificacaoPreferenciaDto {
  final int? id;
  final String evento;
  final String canal;
  final bool ativo;

  const NotificacaoPreferenciaDto({
    this.id,
    required this.evento,
    required this.canal,
    required this.ativo,
  });

  static NotificacaoPreferenciaDto? tryParse(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final evento = raw['evento']?.toString();
    final canal = raw['canal']?.toString();
    if (evento == null ||
        canal == null ||
        evento.isEmpty ||
        canal.isEmpty) {
      return null;
    }
    final ativoRaw = raw['ativo'];
    final ativo =
        ativoRaw is bool ? ativoRaw : ativoRaw != false && ativoRaw != 0;
    int? pid;
    final idRaw = raw['id'];
    if (idRaw is int) {
      pid = idRaw;
    } else if (idRaw is num) {
      pid = idRaw.toInt();
    }
    return NotificacaoPreferenciaDto(
      id: pid,
      evento: evento,
      canal: canal.trim(),
      ativo: ativo,
    );
  }
}

/// Payload de atualização para `PUT /api/notificacoes/preferencias`.
class NotificacaoPreferenciaUpdate {
  final String evento;
  final String canal;
  final bool ativo;

  const NotificacaoPreferenciaUpdate({
    required this.evento,
    required this.canal,
    required this.ativo,
  });

  Map<String, dynamic> toJson() => {
        'evento': evento,
        'canal': canal,
        'ativo': ativo,
      };
}

class NotificacaoPreferenciasService {
  final http.Client _client;
  final AuthService _authService;

  NotificacaoPreferenciasService(this._client, this._authService);

  /// Preferências efectivas por chave `"evento|canal"` (ausência ⇒ activo por omissão true).
  static Map<String, bool> preferenceMap(List<NotificacaoPreferenciaDto> list) {
    final map = <String, bool>{};
    for (final p in list) {
      map['${p.evento}|${p.canal}'] = p.ativo;
    }
    return map;
  }

  static String preferenceKey(String evento, String canal) => '$evento|$canal';

  /// Um grupo só aparece ligado quando todos os eventos respectivos estão activos neste canal.
  static bool readGroupAggregate(
    Map<String, bool> prefs,
    List<String> eventos,
    String canal,
  ) {
    if (eventos.isEmpty) return true;
    for (final e in eventos) {
      if (prefs[preferenceKey(e, canal)] == false) {
        return false;
      }
    }
    return true;
  }

  /// Ligado só quando todos os eventos estão activos em **todos** os [canais] listados.
  static bool readGroupAggregateMultiCanal(
    Map<String, bool> prefs,
    List<String> eventos,
    List<String> canais,
  ) {
    if (eventos.isEmpty) return true;
    for (final e in eventos) {
      for (final c in canais) {
        if (prefs[preferenceKey(e, c)] == false) {
          return false;
        }
      }
    }
    return true;
  }

  Future<List<NotificacaoPreferenciaDto>?> getPreferencias() async {
    try {
      final accessToken = await _authService.getSavedToken();
      if (accessToken == null || accessToken.isEmpty) {
        debugPrint('NotificacaoPreferenciasService: sem token.');
        return null;
      }

      final uri =
          Uri.parse('${ApiConstants.notificacoesEndpoint}/preferencias');
      final response = await _client
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $accessToken',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        debugPrint(
            'NotificacaoPreferenciasService GET ${response.statusCode}');
        return null;
      }

      final body = json.decode(response.body);
      if (body is! Map<String, dynamic> || body['success'] != true) {
        return null;
      }
      final data = body['data'];
      if (data is! Map<String, dynamic>) return null;
      final listRaw = data['preferencias'];
      if (listRaw is! List) return [];

      final out = <NotificacaoPreferenciaDto>[];
      for (final raw in listRaw) {
        final item = NotificacaoPreferenciaDto.tryParse(raw);
        if (item != null) {
          out.add(item);
        }
      }
      return out;
    } catch (e, st) {
      debugPrint('NotificacaoPreferenciasService get: $e\n$st');
      return null;
    }
  }

  Future<bool> putPreferencias(List<NotificacaoPreferenciaUpdate> updates) async {
    if (updates.isEmpty) return true;
    try {
      final accessToken = await _authService.getSavedToken();
      if (accessToken == null || accessToken.isEmpty) {
        return false;
      }

      final uri =
          Uri.parse('${ApiConstants.notificacoesEndpoint}/preferencias');
      final payload = {'preferencias': updates.map((e) => e.toJson()).toList()};

      final response = await _client
          .put(
            uri,
            headers: {
              'Authorization': 'Bearer $accessToken',
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: json.encode(payload),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        debugPrint(
            'NotificacaoPreferenciasService PUT ${response.statusCode} ${response.body}');
        return false;
      }

      final decoded = json.decode(response.body);
      return decoded is Map && decoded['success'] == true;
    } catch (e, st) {
      debugPrint('NotificacaoPreferenciasService put: $e\n$st');
      return false;
    }
  }

  Future<bool> aplicarGrupoCanal({
    required NotificationPreferenceUiGroup grupo,
    required String canal,
    required bool ativo,
  }) async {
    final eventos =
        notificationEventsByUiGroup[grupo] ?? const <String>[];
    if (eventos.isEmpty) return true;

    final updates = eventos
        .map((e) => NotificacaoPreferenciaUpdate(
              evento: e,
              canal: canal,
              ativo: ativo,
            ))
        .toList();
    return putPreferencias(updates);
  }

  /// Actualiza vários canais ao mesmo tempo (mesmo grupo de eventos, mesmo `ativo`).
  Future<bool> aplicarGrupoCanais({
    required NotificationPreferenceUiGroup grupo,
    required List<String> canais,
    required bool ativo,
  }) async {
    final eventos =
        notificationEventsByUiGroup[grupo] ?? const <String>[];
    if (eventos.isEmpty || canais.isEmpty) return true;

    final updates = <NotificacaoPreferenciaUpdate>[];
    for (final c in canais) {
      for (final e in eventos) {
        updates.add(
          NotificacaoPreferenciaUpdate(
            evento: e,
            canal: c,
            ativo: ativo,
          ),
        );
      }
    }
    return putPreferencias(updates);
  }
}
