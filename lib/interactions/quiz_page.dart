import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../api/quiz_service.dart';
import '../api/auth_service.dart';
import '../widgets/skeleton_loader.dart';
import '../services/global_refresh_service.dart';

class QuizPage extends StatefulWidget {
  final Function(int)? onNavigate;
  final String quizId;
  final String? pontos;
  final String? valueIcon;
  final String? titulo;
  final String? subtitulo;
  final String? descricao; // Descrição do quiz
  final String? imagemUrl; // URL da imagem do quiz
  final String? instrucoes; // Instruções do quiz

  const QuizPage({
    super.key,
    this.onNavigate,
    required this.quizId,
    this.pontos,
    this.valueIcon,
    this.titulo,
    this.subtitulo,
    this.descricao,
    this.imagemUrl,
    this.instrucoes,
  });

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  int currentStep = 0; // 0 = preview, 1+ = perguntas, último = confirmação
  int currentQuestion = 0;
  bool showConfetti = false;
  bool isLoading = false;
  bool isSubmitting = false;
  Map<String, dynamic>? quizData;
  Map<String, String> answers =
      {}; // Armazena as respostas: questionId -> texto da resposta
  Map<String, dynamic>? resultData; // Resultado do envio
  bool isRespondido = false; // Indica se o quiz já foi respondido
  String _selectedGifPath =
      'assets/images/animacao.gif'; // Inicializa com um valor padrão

  @override
  void initState() {
    super.initState();
    isLoading = false; // Preview não precisa carregar dados
    _selectRandomGif(); // Seleciona o GIF logo no início
    // Carrega os dados para verificar se já foi respondido
    _checkIfRespondido();
    // Atualiza os pontos ao abrir a página
    _updateUserPoints();
  }

  Future<void> _checkIfRespondido() async {
    try {
      final authService = AuthService(http.Client());
      final quizService = QuizService(http.Client(), authService);
      final quizIdInt = int.tryParse(widget.quizId);

      if (quizIdInt != null) {
        final data = await quizService.getQuizPerguntas(quizIdInt);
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
  /// Sempre chamado após enviar resposta de quiz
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

  Future<void> _loadQuizDetails() async {
    debugPrint('');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('🚀 INICIANDO CARREGAMENTO DO QUIZ');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('🆔 Quiz ID recebido: ${widget.quizId}');
    debugPrint('═══════════════════════════════════════════');

    setState(() => isLoading = true);

    try {
      final authService = AuthService(http.Client());
      final quizService = QuizService(http.Client(), authService);

      final quizIdInt = int.tryParse(widget.quizId);
      if (quizIdInt == null) {
        debugPrint('❌ Quiz ID inválido: ${widget.quizId}');
        setState(() => isLoading = false);
        return;
      }

      final data = await quizService.getQuizPerguntas(quizIdInt);

      if (data != null) {
        debugPrint('✅ Quiz carregado com sucesso!');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('📋 DADOS COMPLETOS DO QUIZ');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('🆔 Quiz ID: ${data['quiz_id']}');
        debugPrint('📝 Quiz Título: ${data['quiz_titulo']}');
        if (data.containsKey('max_tentativas')) {
          debugPrint('🔄 Máximo de tentativas: ${data['max_tentativas']}');
        }
        if (data.containsKey('pontuacao_minima')) {
          debugPrint('🎯 Pontuação mínima: ${data['pontuacao_minima']}%');
        }
        if (data.containsKey('respondido')) {
          debugPrint('✅ Respondido: ${data['respondido']}');
        }
        debugPrint('');

        final perguntas = data['perguntas'] as List;
        debugPrint('📊 Total de perguntas: ${perguntas.length}');
        debugPrint('');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('📝 PERGUNTAS COMPLETAS DO QUIZ');
        debugPrint('═══════════════════════════════════════════');

        for (var i = 0; i < perguntas.length; i++) {
          final pergunta = perguntas[i] as Map<String, dynamic>;
          debugPrint('');
          debugPrint('📋 PERGUNTA ${i + 1}:');
          debugPrint('   ID: ${pergunta['id']}');
          debugPrint('   Quiz ID: ${pergunta['quiz_id']}');
          debugPrint('   Pergunta: ${pergunta['pergunta']}');
          if (pergunta.containsKey('descricao') &&
              pergunta['descricao'] != null) {
            debugPrint('   Descrição: ${pergunta['descricao']}');
          }
          debugPrint('   Ordem: ${pergunta['ordem']}');
          debugPrint(
              '   Obrigatória: ${pergunta['obrigatoria'] == 1 ? "SIM" : "NÃO"}');

          final opcoes = pergunta['opcoes'] as List?;
          if (opcoes != null && opcoes.isNotEmpty) {
            debugPrint('   Opções (${opcoes.length}):');
            for (var j = 0; j < opcoes.length; j++) {
              final opcao = opcoes[j] as Map<String, dynamic>;
              debugPrint(
                  '      ${j + 1}. ID: ${opcao['id']}, Texto: "${opcao['texto']}"');
            }
          } else {
            debugPrint('   Opções: Nenhuma opção disponível');
          }

          if (pergunta.containsKey('created_at')) {
            debugPrint('   Criada em: ${pergunta['created_at']}');
          }
          if (pergunta.containsKey('updated_at')) {
            debugPrint('   Atualizada em: ${pergunta['updated_at']}');
          }
        }

        debugPrint('');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('📋 JSON COMPLETO DAS PERGUNTAS');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('${json.encode(data)}');
        debugPrint('═══════════════════════════════════════════');

        setState(() {
          quizData = data;
          isRespondido = data['respondido'] == true;
          isLoading = false;
        });
      } else {
        debugPrint('❌ Não foi possível carregar o quiz');
        setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar quiz: $e');
      setState(() => isLoading = false);
    }
  }

  bool _canAdvanceQuestion() {
    if (quizData == null) return false;

    final questions = quizData!['perguntas'] as List;
    if (currentQuestion >= questions.length) return true;

    final question = questions[currentQuestion] as Map<String, dynamic>;
    final isRequired = (question['obrigatoria'] as int? ?? 0) == 1;
    final questionId = question['id'].toString();

    // Se não é obrigatória, pode avançar mesmo sem resposta
    if (!isRequired) return true;

    // Se é obrigatória, precisa ter resposta
    return answers.containsKey(questionId) &&
        answers[questionId] != null &&
        answers[questionId]!.isNotEmpty;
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

  Future<void> _submitQuiz() async {
    debugPrint('');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('🚀 MÉTODO _submitQuiz() CHAMADO');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('📋 currentStep: $currentStep');
    debugPrint('📋 quizData é null? ${quizData == null}');
    debugPrint('📋 answers: ${answers.toString()}');
    debugPrint('📋 Total de respostas: ${answers.length}');
    debugPrint('═══════════════════════════════════════════');

    setState(() => isSubmitting = true);

    try {
      if (quizData == null) {
        debugPrint('❌ quizData é null! Não é possível enviar.');
        setState(() => isSubmitting = false);
        return;
      }

      final authService = AuthService(http.Client());
      final quizService = QuizService(http.Client(), authService);

      final quizIdInt = int.parse(widget.quizId);

      // Formata as respostas no formato da API: { "respostas": { "1": "50 km/h", "2": "Advertência" } }
      final Map<String, dynamic> respostas = {};
      answers.forEach((questionId, answerText) {
        respostas[questionId] = answerText;
      });

      final payload = {'respostas': respostas};

      debugPrint('📦 Payload completo:');
      debugPrint('   ${json.encode(payload)}');
      debugPrint('═══════════════════════════════════════════');

      final result = await quizService.submitQuizRespostas(quizIdInt, payload);

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📥 RESULTADO DO ENVIO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('✅ Sucesso? ${result != null ? "SIM" : "NÃO"}');
      if (result != null) {
        debugPrint('📊 Dados do resultado:');
        debugPrint('   ${json.encode(result)}');
      }
      debugPrint('═══════════════════════════════════════════');

      // Atualiza os pontos do usuário após enviar o quiz
      await _updateUserPoints();

      setState(() => isSubmitting = false);

      // Sempre seleciona o GIF antes de mostrar o confete
      _selectRandomGif();

      debugPrint('🎬 GIF selecionado: $_selectedGifPath');

      if (result != null) {
        resultData = result;
      }

      // Atualiza o estado para mostrar a tela de confirmação com o GIF
      setState(() {
        showConfetti = true;
        currentStep = 2; // Vai para confirmação
      });

      debugPrint(
          '✅ Estado atualizado: showConfetti=$showConfetti, currentStep=$currentStep');

      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() => showConfetti = false);
          debugPrint('⏰ GIF escondido após 3 segundos');
        }
      });
    } catch (e) {
      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO PREPARAR ENVIO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      
      // Atualiza os pontos mesmo em caso de erro (pode ter sido enviado parcialmente)
      await _updateUserPoints();
      
      setState(() => isSubmitting = false);
      // Mesmo com erro, mostra confirmação
      _selectRandomGif();
      setState(() {
        showConfetti = true;
        currentStep = 2;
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

    if (currentStep == 0) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: _buildStepContent(),
      );
    }

    if (quizData == null && currentStep > 0) {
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
        body: Center(child: Text('Quiz não encontrado')),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: _buildStepContent(),
    );
  }

  Widget _buildStepContent() {
    if (currentStep == 0) {
      return _buildInitialStep();
    }

    if (quizData == null && currentStep > 0) {
      _loadQuizDetails();
      return const FullScreenSkeleton();
    }

    if (quizData == null) {
      return _buildInitialStep();
    }

    final questions = quizData!['perguntas'] as List;
    if (currentStep == 1) {
      if (currentQuestion >= questions.length) {
        return _buildConfirmationStep();
      }
      return _buildQuizStep();
    }

    return _buildConfirmationStep();
  }

  Widget _buildInitialStep() {
    return Column(
      children: [
        // Imagem grande no topo (similar à página de formação e feedback)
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
                              child: Icon(Icons.quiz,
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
                              child: Icon(Icons.quiz,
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
                        onTap: () =>
                            Navigator.of(context).popUntil((route) => route.isFirst),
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
                      if (widget.pontos != null)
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
                  child: Icon(Icons.quiz,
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
                        onTap: () =>
                            Navigator.of(context).popUntil((route) => route.isFirst),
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
                      if (widget.pontos != null)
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
                    'QUIZ',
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
                  widget.titulo ?? 'Quiz',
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
                      quizData?['descricao'] as String? ??
                      quizData?['subtitulo'] as String? ??
                      widget.subtitulo ??
                      'Teste seus conhecimentos sobre segurança e boas práticas no transporte público.',
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF888888),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Instruções',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF222222),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.instrucoes ??
                      quizData?['instrucoes'] as String? ??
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
                            debugPrint('');
                            debugPrint(
                                '═══════════════════════════════════════════');
                            debugPrint('🔘 BOTÃO "INICIAR QUIZ" CLICADO');
                            debugPrint(
                                '═══════════════════════════════════════════');
                            debugPrint('🆔 Quiz ID: ${widget.quizId}');
                            debugPrint(
                                '═══════════════════════════════════════════');

                            _loadQuizDetails().then((_) async {
                              debugPrint('');
                              debugPrint(
                                  '═══════════════════════════════════════════');
                              debugPrint('📥 CALLBACK DO _loadQuizDetails');
                              debugPrint(
                                  '═══════════════════════════════════════════');
                              debugPrint(
                                  '   quizData é null? ${quizData == null}');
                              debugPrint('   mounted? $mounted');
                              debugPrint('   isLoading? $isLoading');
                              debugPrint('   isRespondido? $isRespondido');

                              // Atualiza os pontos ao iniciar o quiz
                              await _updateUserPoints();

                              if (mounted) {
                                if (quizData != null && !isRespondido) {
                                  final questions =
                                      quizData!['perguntas'] as List;
                                  debugPrint(
                                      '✅ Quiz carregado! Avançando para step 1');
                                  debugPrint(
                                      '✅ Total de perguntas: ${questions.length}');
                                  debugPrint(
                                      '✅ Quiz Título: ${quizData!['quiz_titulo']}');
                                  setState(() {
                                    currentStep = 1;
                                    currentQuestion = 0;
                                    answers = {};
                                  });
                                } else {
                                  debugPrint(
                                      '❌ quizData é null ou quiz já foi respondido!');
                                  debugPrint(
                                      '❌ Verifique os logs acima para ver a resposta da API');
                                  debugPrint(
                                      '═══════════════════════════════════════════');
                                }
                              } else {
                                debugPrint('⚠️ Widget não está montado');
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
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                            isRespondido
                                ? 'Já finalizou esta interação'
                                : 'Iniciar Quiz',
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

  Widget _buildQuizStep() {
    if (quizData == null) return Container();

    final questions = quizData!['perguntas'] as List;
    if (currentQuestion >= questions.length) {
      return _buildConfirmationStep();
    }

    final question = questions[currentQuestion] as Map<String, dynamic>;
    final questionId = question['id'].toString();
    final questionText = question['pergunta'] as String;
    final options = question['opcoes'] as List;
    final selectedAnswer = answers[questionId];
    final isRequired = (question['obrigatoria'] as int? ?? 0) == 1;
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
                    quizData!['quiz_titulo'] ?? widget.titulo ?? 'Quiz',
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
          Row(
            children: [
              Text(
                'Pergunta ${currentQuestion + 1} de ${questions.length}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF666666),
                ),
              ),
              const Spacer(),
              Text(
                '${((currentQuestion + 1) / questions.length * 100).round()}%',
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
            value: (currentQuestion + 1) / questions.length,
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
                    fontSize: 20,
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
          ...options.map<Widget>((option) {
            final optionText = option['texto'] as String;
            final isSelected = selectedAnswer == optionText;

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
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF666666),
                          width: 2,
                        ),
                        color: isSelected ? Colors.white : Colors.transparent,
                      ),
                      child: isSelected
                          ? const Icon(Icons.check,
                              size: 12, color: Colors.black)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        optionText,
                        style: TextStyle(
                          fontSize: 16,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF222222),
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    if (currentQuestion > 0) {
                      setState(() {
                        currentQuestion--;
                      });
                    } else {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                      side: const BorderSide(color: Colors.black),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                  ),
                  child: Text(
                    currentQuestion > 0 ? 'Anterior' : 'Voltar',
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: _canAdvanceQuestion() && !isSubmitting
                      ? () {
                          if (currentQuestion < questions.length - 1) {
                            setState(() {
                              currentQuestion++;
                            });
                          } else {
                            // Última pergunta - envia
                            _submitQuiz();
                          }
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        _canAdvanceQuestion() ? Colors.black : Colors.grey,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                  ),
                  child: isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          currentQuestion < questions.length - 1
                              ? 'Próxima'
                              : 'Finalizar',
                          style: TextStyle(
                            color: _canAdvanceQuestion()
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
                            'QUIZ',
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
                      quizData?['quiz_titulo'] ?? widget.titulo ?? 'Quiz',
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
              repeat: ImageRepeat.noRepeat,
              key: ValueKey(
                  'confetti_quiz_${DateTime.now().millisecondsSinceEpoch}'),
              gaplessPlayback: true,
            ),
          ),
      ],
    );
  }
}
