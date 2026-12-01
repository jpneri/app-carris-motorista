import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../api/feedback_service.dart';
import '../api/auth_service.dart';
import '../widgets/skeleton_loader.dart';
import '../services/global_refresh_service.dart';

class FeedbackDetailPage extends StatefulWidget {
  final String feedbackUuid; // Pode ser ID como string
  final Function(int)? onNavigate;
  final String? pontos; // Pontos do feedback (ex: "+60")
  final String? valueIcon; // Ícone dos pontos (ex: "assets/images/estela.png")
  final String? titulo; // Título do feedback
  final String? subtitulo; // Subtítulo do feedback
  final String? descricao; // Descrição do feedback
  final String? imagemUrl; // URL da imagem do feedback

  const FeedbackDetailPage({
    super.key,
    required this.feedbackUuid,
    this.onNavigate,
    this.pontos,
    this.valueIcon,
    this.titulo,
    this.subtitulo,
    this.descricao,
    this.imagemUrl,
  });

  @override
  State<FeedbackDetailPage> createState() => _FeedbackDetailPageState();
}

class _FeedbackDetailPageState extends State<FeedbackDetailPage> {
  int currentStep = 0; // 0 = preview, 1+ = perguntas, último = confirmação
  bool showConfetti = false;
  bool isLoading = true;
  bool isSubmitting = false; // Flag para mostrar loading ao enviar
  Map<String, dynamic>? feedbackData;
  Map<String, dynamic> answers = {}; // Armazena as respostas
  bool isRespondido = false; // Indica se o feedback já foi respondido
  late final String _selectedGifPath;
  final Map<String, TextEditingController> _textControllers = {};
  String? _loadedDescription; // Descrição carregada da API

  TextEditingController _getTextController(
    String questionId,
    String initialValue,
  ) {
    final existing = _textControllers[questionId];
    if (existing != null) {
      if (existing.text != initialValue) {
        existing.value = TextEditingValue(
          text: initialValue,
          selection: TextSelection.collapsed(offset: initialValue.length),
        );
      }
      return existing;
    }

    final controller = TextEditingController(text: initialValue);
    _textControllers[questionId] = controller;
    return controller;
  }

  void _clearTextControllers() {
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    _textControllers.clear();
  }

  @override
  void initState() {
    super.initState();
    // Não carrega perguntas imediatamente - só quando clicar em "Iniciar"
    // A tela de preview não precisa das perguntas
    isLoading = false;
    // Carrega os dados para verificar se já foi respondido
    _checkIfRespondido();
    // Atualiza os pontos ao abrir a página
    _updateUserPoints();
  }

  Future<void> _checkIfRespondido() async {
    try {
      final authService = AuthService(http.Client());
      final feedbackService = FeedbackService(http.Client(), authService);
      final feedbackId = int.tryParse(widget.feedbackUuid);

      if (feedbackId != null) {
        final data = await feedbackService.getFeedbackPerguntas(feedbackId);
        if (data != null && mounted) {
          setState(() {
            isRespondido = data['respondido'] == true;
          });
        }
      }
    } catch (e) {
      // Ignora erros silenciosamente
    }
  }

  /// Atualiza os pontos do usuário (ouro, diamante e pontuação geral)
  /// Chama GET /api/auth/me para buscar dados atualizados do servidor
  /// Sempre chamado após enviar resposta de feedback
  Future<void> _updateUserPoints() async {
    try {
      // Atualiza dados do usuário via GET /api/auth/me
      // Isso busca: ouro, diamante, pontuacao, nivel
      final authService = AuthService(http.Client());
      await authService.refreshUserData();

      // Aguarda um pequeno delay para garantir que os dados foram salvos
      await Future.delayed(const Duration(milliseconds: 300));

      // Notifica atualização de pontos e notificações para todos os widgets
      GlobalRefreshService.refreshPointsAndNotifications();
    } catch (e) {
      // Silenciosamente ignora erros
    }
  }

  Future<void> _loadFeedbackDetails() async {
    setState(() => isLoading = true);

    try {
      final authService = AuthService(http.Client());
      final feedbackService = FeedbackService(http.Client(), authService);

      // Converte feedbackUuid (string) para int (ID)
      final feedbackId = int.tryParse(widget.feedbackUuid);

      if (feedbackId == null) {
        setState(() => isLoading = false);
        return;
      }

      // Se não temos a descrição, busca da lista de feedbacks
      if (widget.descricao == null || widget.descricao!.isEmpty) {
        try {
          final feedbacks = await feedbackService.getFeedbackList();
          final feedback = feedbacks.firstWhere(
            (fb) => fb['id'].toString() == widget.feedbackUuid,
            orElse: () => {},
          );
          if (feedback.isNotEmpty && feedback['descricao'] != null) {
            // Salva a descrição encontrada
            _loadedDescription = feedback['descricao'] as String?;
            debugPrint('✅ Descrição encontrada na lista: $_loadedDescription');
          }
        } catch (e) {
          debugPrint('⚠️ Não foi possível buscar descrição da lista: $e');
        }
      }

      // Usa a nova API para buscar perguntas
      final data = await feedbackService.getFeedbackPerguntas(feedbackId);

      if (data != null) {
        setState(() {
          feedbackData = data;
          isRespondido = data['respondido'] == true;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  void _selectRandomGif() {
    final List<String> gifPaths = [
      'assets/images/animacao.gif',
      'assets/images/animacao1.gif',
      'assets/images/animacao2.gif',
      'assets/images/animacao3.gif',
      'assets/images/animacao4.gif',
    ];

    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    for (var path in gifPaths) {
      PaintingBinding.instance.imageCache.evict(AssetImage(path));
    }

    final random = Random().nextInt(gifPaths.length);
    _selectedGifPath = gifPaths[random];
  }

  bool _validateCurrentQuestion() {
    if (feedbackData == null) return false;

    final questions = feedbackData!['perguntas'] as List;
    if (currentStep == 0 || currentStep > questions.length) return true;

    final question = questions[currentStep - 1];
    final isRequired = (question['obrigatoria'] as int? ?? 0) == 1;
    final questionId = question['id'].toString(); // ID da pergunta como string

    if (!isRequired) return true;

    return answers.containsKey(questionId) && answers[questionId] != null;
  }

  Future<void> _submitFeedback() async {
    setState(() => isSubmitting = true);

    try {
      if (feedbackData == null) {
        setState(() => isSubmitting = false);
        return;
      }

      final questions = feedbackData!['perguntas'] as List;
      final feedbackId = int.parse(widget.feedbackUuid);

      // Formata as respostas no novo formato da API
      final Map<String, dynamic> respostas = {};

      for (var entry in answers.entries) {
        final questionId = entry.key;
        final answerValue = entry.value;

        // Encontra a pergunta correspondente para saber o tipo
        final question = questions.firstWhere(
          (q) => q['id'].toString() == questionId,
          orElse: () => {},
        );

        if (question.isNotEmpty) {
          final questionType = question['tipo'] as String;

          // Formata a resposta conforme o tipo
          if (questionType == 'selecao_unica') {
            respostas[questionId] = answerValue as String;
          } else if (questionType == 'selecao_multipla') {
            respostas[questionId] = answerValue as List<String>;
          } else if (questionType == 'texto') {
            respostas[questionId] = answerValue as String;
          } else if (questionType == 'avaliacao_qualidade' ||
              questionType == 'avaliacao_dificuldade') {
            respostas[questionId] = answerValue as int;
          }
        }
      }

      final payload = {
        'respostas': respostas,
      };

      // Envia para a API
      final authService = AuthService(http.Client());
      final feedbackService = FeedbackService(http.Client(), authService);

      await feedbackService.submitFeedbackRespostas(
        feedbackId,
        payload,
      );

      // Atualiza os pontos do usuário após enviar o feedback
      await _updateUserPoints();

      setState(() => isSubmitting = false);

      // Sempre vai para a tela de sucesso (mesmo com erro)
      _selectRandomGif();

      setState(() {
        showConfetti = true;
        currentStep = questions.length + 1;
      });

      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() => showConfetti = false);
        }
      });
    } catch (e) {
      // Atualiza os pontos mesmo em caso de erro (pode ter sido enviado parcialmente)
      await _updateUserPoints();

      setState(() => isSubmitting = false);

      // Mesmo com erro, vai para tela de sucesso
      _selectRandomGif();

      final questions = feedbackData!['perguntas'] as List;
      setState(() {
        showConfetti = true;
        currentStep = questions.length + 1;
      });

      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() => showConfetti = false);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const FullScreenSkeleton();
    }

    // Se está na tela de preview (step 0), mostra mesmo sem feedbackData
    if (currentStep == 0) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: _buildStepContent(),
      );
    }

    // Se não está na preview e não tem dados, mostra erro
    if (feedbackData == null && currentStep > 0) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: Colors.black),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(child: Text('Feedback não encontrado')),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: _buildStepContent(),
    );
  }

  @override
  void dispose() {
    _clearTextControllers();
    super.dispose();
  }

  Widget _buildStepContent() {
    if (currentStep == 0) {
      return _buildPreviewStep();
    }

    // Se ainda não carregou as perguntas e não está na tela de preview, carrega
    if (feedbackData == null && currentStep > 0) {
      _loadFeedbackDetails();
      return const FullScreenSkeleton();
    }

    if (feedbackData == null) {
      return _buildPreviewStep();
    }

    final questions = feedbackData!['perguntas'] as List;
    if (currentStep <= questions.length) {
      return _buildQuestionStep(questions[currentStep - 1], currentStep - 1);
    }

    return _buildConfirmationStep();
  }

  Widget _buildPreviewStep() {
    return Column(
      children: [
        // Imagem grande no topo (similar à página de formação)
        if (widget.imagemUrl != null && widget.imagemUrl!.isNotEmpty)
          Container(
            height: 300,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Imagem de fundo full screen
                widget.imagemUrl!.startsWith('http')
                    ? Image.network(
                        widget.imagemUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: const Color(0xFFF0F0F0),
                            child: const Center(
                              child: Icon(Icons.feedback_outlined,
                                  size: 64, color: Color(0xFFCCCCCC)),
                            ),
                          );
                        },
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            color: const Color(0xFFF0F0F0),
                            child: const Center(
                              child: CircularProgressIndicator(),
                            ),
                          );
                        },
                      )
                    : Image.asset(
                        widget.imagemUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: const Color(0xFFF0F0F0),
                            child: const Center(
                              child: Icon(Icons.feedback_outlined,
                                  size: 64, color: Color(0xFFCCCCCC)),
                            ),
                          );
                        },
                      ),
                // Gradiente escuro na parte inferior (só se tem imagem)
                if (widget.imagemUrl != null && widget.imagemUrl!.isNotEmpty)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 100,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.6),
                          ],
                        ),
                      ),
                    ),
                  ),
                // Botão voltar e pontos sobrepostos
                Positioned(
                  top: MediaQuery.of(context).padding.top,
                  left: 20,
                  right: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x1A000000),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 20,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      // Mostra pontos se disponível
                      if (widget.pontos != null && widget.pontos!.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.06),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Image.asset(
                                widget.valueIcon ?? 'assets/images/estela.png',
                                width: 24,
                                height: 24,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.pontos!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                  color: Color(0xFF222222),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const SizedBox(width: 40),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          // Se não tiver imagem, mostra Container de 300px com fundo cinza (igual à formação)
          Container(
            height: 300,
            width: double.infinity,
            color: const Color(0xFFF0F0F0),
            child: Stack(
              children: [
                const Center(
                  child: Icon(Icons.feedback_outlined,
                      size: 64, color: Color(0xFFCCCCCC)),
                ),
                // Botão voltar e pontos sobrepostos
                Positioned(
                  top: MediaQuery.of(context).padding.top,
                  left: 20,
                  right: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x1A000000),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 20,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      // Mostra pontos se disponível
                      if (widget.pontos != null && widget.pontos!.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.06),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Image.asset(
                                widget.valueIcon ?? 'assets/images/estela.png',
                                width: 24,
                                height: 24,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.pontos!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                  color: Color(0xFF222222),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const SizedBox(width: 40),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    'FEEDBACK',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  widget.titulo ?? feedbackData?['feedback_nome'] ?? 'Feedback',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF222222),
                    fontFamily: 'Inter',
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Descrição',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF222222),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.descricao ??
                      _loadedDescription ??
                      feedbackData?['feedback_descricao'] as String? ??
                      feedbackData?['descricao'] as String? ??
                      feedbackData?['subtitulo'] as String? ??
                      widget.subtitulo ??
                      'Responda todas as perguntas com atenção. Você pode revisar suas respostas antes de enviar.',
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF888888),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 48),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: (isLoading || isRespondido)
                        ? null
                        : () {
                            // Carrega as perguntas quando clicar em "Iniciar"
                            _loadFeedbackDetails().then((_) async {
                              // Atualiza os pontos ao iniciar o feedback
                              await _updateUserPoints();

                              if (mounted) {
                                if (feedbackData != null && !isRespondido) {
                                  setState(() {
                                    currentStep = 1;
                                    answers = {};
                                    _clearTextControllers();
                                  });
                                }
                              }
                            });
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isRespondido ? Colors.white : Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      elevation: 0,
                    ),
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(
                            isRespondido
                                ? 'Já finalizou esta interação'
                                : 'Iniciar',
                            style: TextStyle(
                              color: isRespondido ? Colors.black : Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionStep(Map<String, dynamic> question, int questionIndex) {
    final totalQuestions = (feedbackData!['perguntas'] as List).length;
    final questionType = question['tipo'] as String;
    final questionText = question['pergunta'] as String;
    final isRequired = (question['obrigatoria'] as int? ?? 0) == 1;
    final questionId = question['id'].toString(); // ID da pergunta como string
    final descricao = question['descricao'] as String?;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 50),
            child: Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () =>
                      Navigator.of(context).popUntil((route) => route.isFirst),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF5F5F5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                      color: Colors.black87,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    feedbackData!['feedback_nome'] ?? 'Feedback',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF222222),
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          // Progress bar estilo quiz
          Row(
            children: [
              Text(
                'Pergunta ${questionIndex + 1} de $totalQuestions',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF666666),
                ),
              ),
              const Spacer(),
              Text(
                '${((questionIndex + 1) / totalQuestions * 100).round()}%',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF666666),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (questionIndex + 1) / totalQuestions,
            backgroundColor: const Color(0xFFE0E0E0),
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.black),
            minHeight: 4,
          ),
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(
                child: Text(
                  questionText,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF222222),
                  ),
                ),
              ),
              if (isRequired)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Obrigatória',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade700,
                    ),
                  ),
                ),
            ],
          ),
          if (descricao != null && descricao.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              descricao,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF888888),
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          const SizedBox(height: 24),
          _buildQuestionWidget(questionType, question, questionId),
          const SizedBox(height: 48),
          // Botões de navegação estilo quiz
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    if (currentStep > 1) {
                      setState(() => currentStep--);
                    } else {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                      side: const BorderSide(color: Colors.black, width: 2),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                  ),
                  child: Text(
                    currentStep > 1 ? 'Voltar' : 'Cancelar',
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: (_validateCurrentQuestion() && !isSubmitting)
                      ? () {
                          if (currentStep < totalQuestions) {
                            setState(() => currentStep++);
                          } else {
                            _submitFeedback();
                          }
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    disabledBackgroundColor: Colors.grey.shade300,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                  ),
                  child: isSubmitting
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            ),
                            SizedBox(width: 12),
                            Text(
                              'Enviando...',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          currentStep < totalQuestions ? 'Próxima' : 'Enviar',
                          style: TextStyle(
                            color: _validateCurrentQuestion()
                                ? Colors.white
                                : Colors.grey.shade500,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionWidget(
      String type, Map<String, dynamic> question, String questionId) {
    switch (type) {
      case 'selecao_unica':
        return _buildOptionQuestion(question, questionId);
      case 'avaliacao_qualidade':
        return _buildRateVisualQuestion(question, questionId);
      case 'avaliacao_dificuldade':
        return _buildRateNumberQuestion(question, questionId);
      case 'selecao_multipla':
        return _buildMultipleButtonQuestion(question, questionId);
      case 'texto':
        return _buildTextQuestion(question, questionId);
      default:
        return Text('Tipo de pergunta não suportado: $type');
    }
  }

  Widget _buildOptionQuestion(
      Map<String, dynamic> question, String questionId) {
    final options = question['opcoes'] as List;
    final selectedValue = answers[questionId];

    return Column(
      children: options.map<Widget>((option) {
        final optionText = option['texto'] as String;
        final isSelected = selectedValue == optionText;

        return GestureDetector(
          onTap: () {
            setState(() {
              answers[questionId] = optionText;
            });
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isSelected ? Colors.black : Colors.white,
              border: Border.all(
                color: isSelected ? Colors.black : const Color(0xFFE0E0E0),
                width: 2,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color:
                          isSelected ? Colors.white : const Color(0xFF666666),
                      width: 2,
                    ),
                    color: isSelected ? Colors.white : Colors.transparent,
                  ),
                  child: isSelected
                      ? const Icon(
                          Icons.check,
                          size: 12,
                          color: Colors.black,
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    optionText,
                    style: TextStyle(
                      fontSize: 16,
                      color:
                          isSelected ? Colors.white : const Color(0xFF222222),
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRateVisualQuestion(
      Map<String, dynamic> question, String questionId) {
    final selectedValue = answers[questionId] as int?;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(5, (index) {
        final rating = index + 1;
        // Preenche todas as estrelas até o valor selecionado
        final isFilled = selectedValue != null && rating <= selectedValue;

        return GestureDetector(
          onTap: () {
            setState(() {
              answers[questionId] = rating;
            });
          },
          child: Column(
            children: [
              Icon(
                isFilled ? Icons.star : Icons.star_border,
                size: 40,
                color: isFilled
                    ? const Color(0xFFFFC107)
                    : const Color(0xFF666666),
              ),
              const SizedBox(height: 4),
              Text(
                '$rating',
                style: TextStyle(
                  fontSize: 12,
                  color: isFilled
                      ? const Color(0xFFFFC107)
                      : const Color(0xFF666666),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildRateNumberQuestion(
      Map<String, dynamic> question, String questionId) {
    final selectedValue = answers[questionId] as int?;
    final questionType = question['tipo'] as String;

    // Para avaliação de dificuldade, usa escala de 1 a 5
    // Para outros tipos, usa escala de 0 a 10
    final isDificuldade = questionType == 'avaliacao_dificuldade';
    final minValue = isDificuldade ? 1 : 0;
    final maxValue = isDificuldade ? 5 : 10;
    final totalOptions = maxValue - minValue + 1;

    return Column(
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: List.generate(totalOptions, (index) {
            final value = minValue + index;
            final isSelected = selectedValue == value;

            return GestureDetector(
              onTap: () {
                setState(() {
                  answers[questionId] = value;
                });
              },
              child: Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF1976D2) : Colors.white,
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF1976D2)
                        : const Color(0xFFE0E0E0),
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$value',
                  style: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF222222),
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        if (isDificuldade)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text('1 - Muito fácil',
                  style: TextStyle(fontSize: 14, color: Color(0xFF888888))),
              Text('5 - Muito difícil',
                  style: TextStyle(fontSize: 14, color: Color(0xFF888888))),
            ],
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text('0 - Muito ruim',
                  style: TextStyle(fontSize: 14, color: Color(0xFF888888))),
              Text('10 - Excelente',
                  style: TextStyle(fontSize: 14, color: Color(0xFF888888))),
            ],
          ),
      ],
    );
  }

  Widget _buildMultipleButtonQuestion(
      Map<String, dynamic> question, String questionId) {
    final options = question['opcoes'] as List;
    final selectedValues = answers[questionId] as List<String>? ?? [];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: options.map<Widget>((option) {
        final optionText = option['texto'] as String;
        final isSelected = selectedValues.contains(optionText);

        return GestureDetector(
          onTap: () {
            setState(() {
              final currentList = List<String>.from(answers[questionId] ?? []);
              if (currentList.contains(optionText)) {
                currentList.remove(optionText);
              } else {
                currentList.add(optionText);
              }
              answers[questionId] = currentList;
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF2196F3)
                  : const Color(0xFF2196F3).withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
              boxShadow: isSelected
                  ? []
                  : [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Text(
              optionText,
              style: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF2196F3),
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTextQuestion(Map<String, dynamic> question, String questionId) {
    final controller =
        _getTextController(questionId, answers[questionId] ?? '');

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE0E0E0)),
        borderRadius: BorderRadius.circular(12),
        color: Colors.white,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(
          controller: controller,
          maxLines: 5,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          inputFormatters: [
            FilteringTextInputFormatter.deny(
                RegExp(r'[\u202A-\u202E\u200E-\u200F]')),
          ],
          onChanged: (value) {
            setState(() {
              // Atualiza a resposta e força rebuild para ativar o botão
              answers[questionId] = value.trim().isNotEmpty ? value : null;
            });
          },
          decoration: const InputDecoration(
            hintText: 'Digite sua resposta aqui...',
            border: InputBorder.none,
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmationStep() {
    return Stack(
      children: [
        Column(
          children: [
            Container(
              padding: const EdgeInsets.only(
                  top: 50, left: 20, right: 20, bottom: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x1A000000),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 20,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.06),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Image.asset(
                          widget.valueIcon ?? 'assets/images/estela.png',
                          width: 24,
                          height: 24,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          widget.pontos ?? '+0',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: Color(0xFF222222),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F0F0),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Icon(Icons.check_circle_outline,
                            size: 64, color: Color(0xFF4CAF50)),
                      ),
                    ),
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Text(
                            'FEEDBACK',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              fontFamily: 'Inter',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4CAF50),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'CONCLUÍDO',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  fontFamily: 'Inter',
                                ),
                              ),
                              const SizedBox(width: 6),
                              Image.asset(
                                widget.valueIcon ?? 'assets/images/estela.png',
                                width: 16,
                                height: 16,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      feedbackData!['feedback_nome'] ?? 'Feedback',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF222222),
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Obrigado pela sua participação!',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF222222),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Suas respostas foram enviadas com sucesso e serão analisadas pela nossa equipe.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF888888),
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 48),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE0E0E0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Já finalizou esta interação',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (showConfetti)
          Positioned.fill(
            child: Image.asset(
              _selectedGifPath,
              width: double.infinity,
              height: double.infinity,
              fit: BoxFit.cover,
              key:
                  ValueKey('confetti_${DateTime.now().millisecondsSinceEpoch}'),
            ),
          ),
      ],
    );
  }
}
