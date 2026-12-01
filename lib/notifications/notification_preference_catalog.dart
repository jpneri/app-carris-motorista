// Mapeamento UI → eventos da documentação «Notificações - Catálogo de Eventos»
// (/doc_api). Canais: email, push, in_app, inbox.

/// Grupo de linhas igual ao texto mostrado em [NotificationSettingsPage].
enum NotificationPreferenceUiGroup {
  interacoesECursos,
  equipas,
  recompensas,
  suasTrocas,
  suasMoedas,
}

/// Eventos REST associados a cada grupo (preferências são por par evento × canal).
const Map<NotificationPreferenceUiGroup, List<String>>
    notificationEventsByUiGroup = {
  NotificationPreferenceUiGroup.interacoesECursos: [
    'content.feedback_published',
    'content.quiz_published',
    'content.desafio_published',
    'content.expiracao_risco',
    'formacao.published',
    'formacao.inscricao_pendente',
  ],
  NotificationPreferenceUiGroup.equipas: [
    'desafio_grupo.convite_enviado',
    'desafio_grupo.solicitacao_entrada',
    'desafio_grupo.membro_aprovado',
    'desafio_grupo.membro_removido',
    'desafio_grupo.equipe_cheia',
    'desafio_grupo.aguardando_correcao_admin',
  ],
  NotificationPreferenceUiGroup.recompensas: [
    'recompensa.publicada',
    'recompensa.escassez',
    'recompensa.promocao',
  ],
  NotificationPreferenceUiGroup.suasTrocas: [
    'troca.status_confirmado',
    'troca.status_disponivel',
    'troca.status_retirada',
    'troca.presente_automatico',
    'troca.retirada_prazo_alerta',
  ],
  NotificationPreferenceUiGroup.suasMoedas: [
    'wallet.expiracao_iminente',
    'wallet.saldo_expirado',
  ],
};

const String preferenceCanalPush = 'push';
const String preferenceCanalEmail = 'email';
const String preferenceCanalInApp = 'in_app';
const String preferenceCanalInbox = 'inbox';

/// Um único grupo de switches na UI aplica aos dois canais (API distingue in_app/inbox).
const List<String> preferenceCanaisCaixaEntrada = <String>[
  preferenceCanalInApp,
  preferenceCanalInbox,
];
