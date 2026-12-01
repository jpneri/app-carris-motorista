class ApiConstants {
  // Definida no build: --dart-define=API_BASE_URL
  static const String baseUrl = String.fromEnvironment('API_BASE_URL');

  /// Falha cedo se o build não informou a URL da API.
  static void validate() {
    if (baseUrl.isEmpty) {
      throw StateError(
        'API_BASE_URL não definida. Compile com '
        '--dart-define=API_BASE_URL (ou --dart-define-from-file).',
      );
    }
  }
  static const String loginEndpoint = '$baseUrl/api/auth/login';
  static const String validateEndpoint = '$baseUrl/api/auth/validate';
  static const String meEndpoint = '$baseUrl/api/auth/me';
  static const String logoutEndpoint = '$baseUrl/api/auth/logout';
  static const String deviceEndpoint = '$baseUrl/api/auth/dispositivo';

  // Novos endpoints unificados
  static const String feedbackListEndpoint = '$baseUrl/api/feedback';
  static const String quizListEndpoint = '$baseUrl/api/quiz';
  static const String desafioListEndpoint = '$baseUrl/api/desafio';

  // Endpoints de Formações
  static const String formacaoCategoriasEndpoint =
      '$baseUrl/api/formacao/categorias';
  static const String formacoesDisponiveisEndpoint =
      '$baseUrl/api/formacoes/disponiveis';
  static const String formacoesMeusCursosEndpoint =
      '$baseUrl/api/formacoes/meus-cursos';
  static const String formacaoInscreverBaseEndpoint = '$baseUrl/api/formacoes';
  static const String formacaoDetalhesBaseEndpoint =
      '$baseUrl/api/formacao'; // GET /api/formacao/{id} (endpoint antigo)
  static const String formacaoConteudoBaseEndpoint =
      '$baseUrl/api/formacoes'; // GET /api/formacoes/{id}/conteudo
  static const String formacaoAulaMarcarConcluidaBaseEndpoint =
      '$baseUrl/api/formacoes/aula'; // POST /api/formacoes/aula/{aula_id}/marcar-concluida

  static const String transacoesEndpoint = '$baseUrl/api/transacoes';
  static const String notificacoesEndpoint = '$baseUrl/api/notificacoes';
  static const String notificacoesContadorEndpoint =
      '$baseUrl/api/notificacoes/contador';

  // Endpoint de Usuários
  static const String usuariosEndpoint = '$baseUrl/api/usuarios';

  // Endpoints de Desafios em Grupo
  static const String desafioGrupoConviteEndpoint =
      '$baseUrl/api/desafio/grupo/convite';
  static const String desafioGrupoDesafioBaseEndpoint =
      '$baseUrl/api/desafio/grupo/desafio';
  // Endpoint base para solicitar entrada - usar com /{convite_id}/solicitar
  static const String desafioGrupoConviteBaseEndpoint = '$baseUrl/api/desafio/grupo/convite';
  static const String desafioGrupoMeusGruposEndpoint =
      '$baseUrl/api/desafio/grupo/meus-grupos';
  // Endpoint base para buscar membros do grupo - usar com /{convite_id}/membros
  static const String desafioGrupoMembrosBaseEndpoint = '$baseUrl/api/desafio/grupo/convite';

  // Endpoints de Recompensas
  static const String recompensaCategoriasEndpoint =
      '$baseUrl/api/recompensa/categorias';
  static const String recompensaListEndpoint = '$baseUrl/api/recompensa';
  static const String recompensaDetalhesBaseEndpoint =
      '$baseUrl/api/recompensa'; // GET /api/recompensa/{id}
  static const String trocaEndpoint = '$baseUrl/api/troca'; // POST /api/troca
  static const String minhasTrocasEndpoint =
      '$baseUrl/api/trocas/minhas-trocas'; // GET /api/trocas/minhas-trocas
}
