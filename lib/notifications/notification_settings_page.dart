import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../api/auth_service.dart';
import '../api/notificacao_preferencias_service.dart';
import '../widgets/user_points_display.dart';
import 'notification_preference_catalog.dart';

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  late final http.Client _httpClient;
  late final AuthService _authService;
  late final NotificacaoPreferenciasService _preferenciasService;

  /// Estado efectivo após fusão GET + optimista (chave `"evento|canal"`).
  Map<String, bool> _prefsEffective = {};

  bool _bootstrapDone = false;
  /// `true` após pelo menos um `GET` bem sucedido (lista pode vir vazia).
  bool _serverPrefsLoaded = false;
  final Set<String> _persistingTags = {};

  @override
  void initState() {
    super.initState();
    _httpClient = http.Client();
    _authService = AuthService(_httpClient);
    _preferenciasService =
        NotificacaoPreferenciasService(_httpClient, _authService);
    _bootstrap();
  }

  @override
  void dispose() {
    _httpClient.close();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await _reloadFromApi(silentFailures: false);
    if (!mounted) return;
    setState(() {
      _bootstrapDone = true;
    });
  }

  Future<void> _reloadFromApi({required bool silentFailures}) async {
    final list = await _preferenciasService.getPreferencias();
    if (!mounted) return;

    if (list == null) {
      setState(() {
        _serverPrefsLoaded = false;
        _prefsEffective = {};
      });
      if (!silentFailures && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Não foi possível carregar as preferências de notificações.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    setState(() {
      _serverPrefsLoaded = true;
      _prefsEffective =
          Map<String, bool>.from(NotificacaoPreferenciasService.preferenceMap(list));
    });
  }

  bool _valorGrupo(NotificationPreferenceUiGroup g, {required bool isEmail}) {
    final canal = isEmail ? preferenceCanalEmail : preferenceCanalPush;
    final eventos =
        notificationEventsByUiGroup[g] ?? const <String>[];
    return NotificacaoPreferenciasService.readGroupAggregate(
      _prefsEffective,
      eventos,
      canal,
    );
  }

  String _persistTag(NotificationPreferenceUiGroup g,
      {required bool isEmail}) {
    final canal = isEmail ? preferenceCanalEmail : preferenceCanalPush;
    return '${g.name}_$canal';
  }

  String _persistTagCaixa(NotificationPreferenceUiGroup g) =>
      '${g.name}_caixa_entrada';

  bool _valorGrupoCaixa(NotificationPreferenceUiGroup g) {
    final eventos =
        notificationEventsByUiGroup[g] ?? const <String>[];
    return NotificacaoPreferenciasService.readGroupAggregateMultiCanal(
      _prefsEffective,
      eventos,
      preferenceCanaisCaixaEntrada,
    );
  }

  Future<void> _onGroupCaixaChanged(
    NotificationPreferenceUiGroup g, {
    required bool newValue,
  }) async {
    final tag = _persistTagCaixa(g);
    if (_persistingTags.contains(tag)) return;

    final eventos =
        notificationEventsByUiGroup[g] ?? const <String>[];
    final previous = Map<String, bool>.from(_prefsEffective);

    setState(() {
      _persistingTags.add(tag);
      for (final e in eventos) {
        for (final c in preferenceCanaisCaixaEntrada) {
          _prefsEffective[NotificacaoPreferenciasService.preferenceKey(e, c)] =
              newValue;
        }
      }
    });

    final ok = await _preferenciasService.aplicarGrupoCanais(
      grupo: g,
      canais: preferenceCanaisCaixaEntrada,
      ativo: newValue,
    );

    if (!mounted) return;

    if (!ok) {
      setState(() {
        _prefsEffective = previous;
        _persistingTags.remove(tag);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Não foi possível guardar. Caixa de entrada: ${_labelGrupo(g)}.',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red.shade800,
        ),
      );
      return;
    }

    setState(() {
      _persistingTags.remove(tag);
    });
  }

  Future<void> _onGroupChanged(
    NotificationPreferenceUiGroup g, {
    required bool isEmail,
    required bool newValue,
  }) async {
    final canal = isEmail ? preferenceCanalEmail : preferenceCanalPush;
    final tag = _persistTag(g, isEmail: isEmail);
    if (_persistingTags.contains(tag)) return;

    final eventos =
        notificationEventsByUiGroup[g] ?? const <String>[];
    final previous = Map<String, bool>.from(_prefsEffective);

    setState(() {
      _persistingTags.add(tag);
      for (final e in eventos) {
        _prefsEffective[NotificacaoPreferenciasService.preferenceKey(e, canal)] =
            newValue;
      }
    });

    final ok =
        await _preferenciasService.aplicarGrupoCanal(grupo: g,
            canal: canal, ativo: newValue);

    if (!mounted) return;

    if (!ok) {
      setState(() {
        _prefsEffective = previous;
        _persistingTags.remove(tag);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text('Não foi possível guardar. ${isEmail ? 'E-mail' : 'Push'}: ${_labelGrupo(g)}.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red.shade800,
        ),
      );
      return;
    }

    setState(() {
      _persistingTags.remove(tag);
    });
  }

  String _labelGrupo(NotificationPreferenceUiGroup g) {
    switch (g) {
      case NotificationPreferenceUiGroup.interacoesECursos:
        return 'Interações e Cursos';
      case NotificationPreferenceUiGroup.equipas:
        return 'Equipas';
      case NotificationPreferenceUiGroup.recompensas:
        return 'Recompensas';
      case NotificationPreferenceUiGroup.suasTrocas:
        return 'Suas Trocas';
      case NotificationPreferenceUiGroup.suasMoedas:
        return 'Suas Moedas';
    }
  }

  Widget _buildNotificationItem({
    required String title,
    required bool value,
    required bool loading,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap:
          loading ? null : () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            bottom: BorderSide(
              color: Color(0xFFEEEEEE),
              width: 1,
            ),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF333333),
                ),
              ),
            ),
            const SizedBox(width: 16),
            if (loading)
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: Colors.white,
                activeTrackColor: const Color(0xFFFFDD01),
              ),
          ],
        ),
      ),
    );
  }

  Widget _linhaEmail(NotificationPreferenceUiGroup g, String titulo) {
    final loading = _persistingTags.contains(_persistTag(g, isEmail: true));
    final v = _valorGrupo(g, isEmail: true);
    return _buildNotificationItem(
      title: titulo,
      value: v,
      loading: loading,
      onChanged: (nv) =>
          _onGroupChanged(g, isEmail: true, newValue: nv),
    );
  }

  Widget _linhaPush(NotificationPreferenceUiGroup g, String titulo) {
    final loading = _persistingTags.contains(_persistTag(g, isEmail: false));
    final v = _valorGrupo(g, isEmail: false);
    return _buildNotificationItem(
      title: titulo,
      value: v,
      loading: loading,
      onChanged: (nv) =>
          _onGroupChanged(g, isEmail: false, newValue: nv),
    );
  }

  Widget _linhaCaixaEntrada(NotificationPreferenceUiGroup g, String titulo) {
    final loading = _persistingTags.contains(_persistTagCaixa(g));
    final v = _valorGrupoCaixa(g);
    return _buildNotificationItem(
      title: titulo,
      value: v,
      loading: loading,
      onChanged: (nv) => _onGroupCaixaChanged(g, newValue: nv),
    );
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF8F8F8),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 8,
                left: 16,
                right: 16,
                bottom: 8,
              ),
              color: const Color(0xFFF8F8F8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const CircleAvatar(
                      radius: 20,
                      backgroundColor: Color(0xFFFFC27D),
                      child: Icon(Icons.person, color: Color(0xFFA62100)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'NÍVEL 1',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF666666),
                    ),
                  ),
                  const Spacer(),
                  const UserPointsDisplay(
                    textColor: Color(0xFF333333),
                  ),
                  const SizedBox(width: 12),
                  const SizedBox(height: 50),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.only(
                  left: 16, right: 12, top: 8, bottom: 8),
              color: Colors.white,
              child: Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(24),
                      child: const Padding(
                        padding: EdgeInsets.all(6.0),
                        child: Icon(
                          Icons.arrow_back_ios_new,
                          color: Colors.black,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Notificações',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF222222),
                      fontFamily: 'Inter',
                    ),
                  ),
                  if (!_serverPrefsLoaded && _bootstrapDone) ...[
                    const Spacer(),
                    TextButton(
                      onPressed:
                          () => _reloadFromApi(silentFailures: false),
                      child: const Text('Atualizar'),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFFEEEEEE)),
            Expanded(
              child: !_bootstrapDone
                  ? const Center(
                      child: CircularProgressIndicator(),
                    )
                  : !_serverPrefsLoaded
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.settings_suggest_rounded,
                                    size: 48, color: Colors.grey.shade600),
                                const SizedBox(height: 16),
                                Text(
                                  'Não conseguimos carregar as suas preferências.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 15,
                                    color: Colors.grey.shade800,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                FilledButton(
                                  onPressed: () =>
                                      _reloadFromApi(silentFailures: false),
                                  child: const Text('Tentar novamente'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Container(
                      color: Colors.white,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(
                                  left: 20, top: 24, bottom: 12),
                              child: Text(
                                'ALERTAS POR E-MAIL',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF797085),
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            _linhaEmail(
                              NotificationPreferenceUiGroup.interacoesECursos,
                              'Interações e Cursos',
                            ),
                            _linhaEmail(
                              NotificationPreferenceUiGroup.equipas,
                              'Equipas',
                            ),
                            _linhaEmail(
                              NotificationPreferenceUiGroup.recompensas,
                              'Recompensas',
                            ),
                            _linhaEmail(
                              NotificationPreferenceUiGroup.suasTrocas,
                              'Suas Trocas',
                            ),
                            _linhaEmail(
                              NotificationPreferenceUiGroup.suasMoedas,
                              'Suas Moedas',
                            ),
                            const Divider(
                              height: 1,
                              thickness: 1,
                              color: Color(0xFFEEEEEE),
                            ),
                            const Padding(
                              padding: EdgeInsets.only(
                                  left: 20, top: 24, bottom: 12),
                              child: Text(
                                'ALERTAS POR NOTIFICAÇÃO PUSH',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF797085),
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            _linhaPush(
                              NotificationPreferenceUiGroup.interacoesECursos,
                              'Interações e Cursos',
                            ),
                            _linhaPush(
                              NotificationPreferenceUiGroup.equipas,
                              'Equipas',
                            ),
                            _linhaPush(
                              NotificationPreferenceUiGroup.recompensas,
                              'Recompensas',
                            ),
                            _linhaPush(
                              NotificationPreferenceUiGroup.suasTrocas,
                              'Suas Trocas',
                            ),
                            _linhaPush(
                              NotificationPreferenceUiGroup.suasMoedas,
                              'Suas Moedas',
                            ),
                            const Divider(
                              height: 1,
                              thickness: 1,
                              color: Color(0xFFEEEEEE),
                            ),
                            const Padding(
                              padding: EdgeInsets.only(
                                  left: 20, top: 24, bottom: 12),
                              child: Text(
                                'NA CAIXA DE ENTRADA (APP)',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF797085),
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            _linhaCaixaEntrada(
                              NotificationPreferenceUiGroup.interacoesECursos,
                              'Interações e Cursos',
                            ),
                            _linhaCaixaEntrada(
                              NotificationPreferenceUiGroup.equipas,
                              'Equipas',
                            ),
                            _linhaCaixaEntrada(
                              NotificationPreferenceUiGroup.recompensas,
                              'Recompensas',
                            ),
                            _linhaCaixaEntrada(
                              NotificationPreferenceUiGroup.suasTrocas,
                              'Suas Trocas',
                            ),
                            _linhaCaixaEntrada(
                              NotificationPreferenceUiGroup.suasMoedas,
                              'Suas Moedas',
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
