import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../api/formacao_service.dart';
import '../api/auth_service.dart';
import '../widgets/skeleton_loader.dart';
import '../services/global_refresh_service.dart';

class FormacaoQuizPage extends StatefulWidget {
  final int formacaoId;
  final String formacaoNome;
  final VoidCallback? onQuizCompleted;

  const FormacaoQuizPage({
    super.key,
    required this.formacaoId,
    required this.formacaoNome,
    this.onQuizCompleted,
  });

  @override
  State<FormacaoQuizPage> createState() => _FormacaoQuizPageState();
}

class _FormacaoQuizPageState extends State<FormacaoQuizPage> {
  int currentStep = 0; // 0 = preview, 1+ = perguntas, último = confirmação
  int currentQuestion = 0;
  bool showConfetti = false;
  bool isLoading = false;
  bool isSubmitting = false;
  Map<String, dynamic>? quizData;
  Map<String, String> answers =
      {}; // Armazena as respostas: questionId -> texto da resposta
  Map<String, dynamic>? resultData; // Resultado do envio
  bool isRespondido = false;
  String _selectedGifPath = 'assets/images/animacao.gif';

  @override
  void initState() {
    super.initState();
    _selectRandomGif();
    _checkIfRespondido();
    _updateUserPoints();
    // Carrega o quiz e inicia automaticamente
    _loadQuizAndStart();
  }

  /// Carrega o quiz e inicia automaticamente (pula a tela de preview)
  Future<void> _loadQuizAndStart() async {
    setState(() => isLoading = true);

    try {
      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      final data = await formacaoService.getFormacaoQuiz(widget.formacaoId);

      if (data != null) {
        setState(() {
          quizData = data;
          isRespondido = data['respondido'] == true;
          isLoading = false;
          // Se não foi respondido, inicia automaticamente nas perguntas
          if (!isRespondido) {
            currentStep = 1;
            currentQuestion = 0;
          } else {
            // Se já foi respondido, mostra a página de sucesso
            currentStep = 2;
            showConfetti = false; // Não mostra confetti ao reabrir
          }
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar quiz: $e');
      setState(() => isLoading = false);
    }
  }

  Future<void> _checkIfRespondido() async {
    try {
      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);
      final data = await formacaoService.getFormacaoQuiz(widget.formacaoId);
      if (data != null && mounted) {
        setState(() {
          isRespondido = data['respondido'] == true;
        });
      }
    } catch (e) {
      // Ignora erros silenciosamente
    }
  }

  Future<void> _updateUserPoints() async {
    try {
      final authService = AuthService(http.Client());
      await authService.refreshUserData();
      await Future.delayed(const Duration(milliseconds: 300));
      GlobalRefreshService.refreshPointsAndNotifications();
    } catch (e) {
      // Silenciosamente ignora erros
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

  Future<void> _submitQuiz() async {
    if (isSubmitting) return;

    setState(() => isSubmitting = true);

    try {
      if (quizData == null) {
        setState(() => isSubmitting = false);
        return;
      }

      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      // Formata as respostas no formato da API: { "respostas": { "pergunta_id": "texto_resposta" } }
      final Map<String, dynamic> respostas = {};
      answers.forEach((questionId, answerText) {
        respostas[questionId] = answerText;
      });

      final payload = {'respostas': respostas};

      final response =
          await formacaoService.submitFormacaoQuiz(widget.formacaoId, payload);

      setState(() => isSubmitting = false);

      if (response != null) {
        final success = response['success'] == true;
        final data = response['data'] as Map<String, dynamic>?;
        final atingiuMinimo = data?['atingiu_minimo'] == true;

        // Atualiza os pontos do usuário após enviar o quiz
        await _updateUserPoints();

        if (success && atingiuMinimo) {
          // Sucesso - atingiu o mínimo
          resultData = data;

          // Seleciona GIF antes de mostrar confetes
          _selectRandomGif();

          // Mostra tela de sucesso
          setState(() {
            showConfetti = true;
            currentStep = 2; // Vai para confirmação (sucesso)
            isRespondido = true;
          });

          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) {
              setState(() => showConfetti = false);
            }
          });
        } else {
          // Não atingiu o mínimo - mostra erro com opção de tentar novamente
          resultData = data;

          // Debug: verifica os dados recebidos
          debugPrint('═══════════════════════════════════════════');
          debugPrint('❌ QUIZ NÃO ATINGIU MÍNIMO');
          debugPrint('═══════════════════════════════════════════');
          debugPrint('response: $response');
          debugPrint('data: $data');
          if (data != null) {
            debugPrint('Keys: ${data.keys.toList()}');
            debugPrint('aproveitamento: ${data['aproveitamento']}');
          }
          debugPrint('═══════════════════════════════════════════');

          setState(() {
            currentStep = 3; // Vai para tela de erro
          });
        }
      } else {
        // Erro na requisição
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao enviar respostas do quiz'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Erro ao submeter quiz: $e');
      setState(() => isSubmitting = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao enviar respostas do quiz'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Reinicia o quiz para nova tentativa
  void _reiniciarQuiz() {
    setState(() {
      answers = {};
      currentQuestion = 0;
      currentStep = 1; // Volta para as perguntas
      resultData = null;
    });
  }

  Widget _buildStepContent() {
    // Se está carregando, mostra skeleton
    if (isLoading) {
      return const FullScreenSkeleton();
    }

    // Se não tem quizData, tenta carregar
    if (quizData == null) {
      _loadQuizAndStart();
      return const FullScreenSkeleton();
    }

    // Se está na etapa de confirmação (após enviar com sucesso) - PRIORIDADE
    // Mostra a página de sucesso com GIF mesmo se já foi respondido
    if (currentStep == 2) {
      return _buildConfirmationStep();
    }

    // Se está na etapa de erro (não atingiu mínimo)
    if (currentStep == 3) {
      return _buildErrorStep();
    }

    // Se está na etapa de perguntas
    if (currentStep == 1) {
      return _buildQuizStep();
    }

    // Se já foi respondido e não está em nenhuma etapa específica, mostra mensagem
    if (isRespondido) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_circle,
                  color: Color(0xFF1BC47D), size: 64),
              const SizedBox(height: 16),
              const Text(
                'Quiz já respondido',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF222222),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Você já completou este quiz.',
                style: TextStyle(
                  fontSize: 16,
                  color: Color(0xFF666666),
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () {
                  // Recarrega dados ao fechar quando quiz já foi respondido
                  if (widget.onQuizCompleted != null) {
                    widget.onQuizCompleted!();
                  }
                  Navigator.of(context).pop(true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                ),
                child: const Text(
                  'Voltar',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Fallback: inicia nas perguntas
    return _buildQuizStep();
  }

  Widget _buildQuizStep() {
    if (quizData == null) return const SizedBox();

    final questions = quizData!['perguntas'] as List;
    final question = questions[currentQuestion] as Map<String, dynamic>;
    final questionId = question['id'].toString();
    final questionText = question['pergunta'] as String;
    final opcoes = question['opcoes'] as List<dynamic>? ?? [];
    final selectedAnswer = answers[questionId];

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
                  onTap: () {
                    // Recarrega dados ao fechar durante as perguntas
                    if (widget.onQuizCompleted != null) {
                      widget.onQuizCompleted!();
                    }
                    Navigator.of(context).pop(true);
                  },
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
                    widget.formacaoNome,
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
          // Progress bar
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: (currentQuestion + 1) / questions.length,
                  backgroundColor: const Color(0xFFE5E5E5),
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.black),
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${currentQuestion + 1}/${questions.length}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF666666),
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Text(
            questionText,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Color(0xFF222222),
              fontFamily: 'Inter',
              height: 1.3,
            ),
          ),
          const SizedBox(height: 24),
          ...opcoes.map((opcao) {
            final opcaoTexto = opcao['texto'] as String;
            final isSelected = selectedAnswer == opcaoTexto;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                onTap: () {
                  setState(() {
                    answers[questionId] = opcaoTexto;
                  });
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.black : Colors.white,
                    border: Border.all(
                      color:
                          isSelected ? Colors.black : const Color(0xFFE5E5E5),
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFFCCCCCC),
                            width: 2,
                          ),
                          color: isSelected ? Colors.white : Colors.transparent,
                        ),
                        child: isSelected
                            ? const Icon(Icons.check,
                                size: 16, color: Colors.black)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          opcaoTexto,
                          style: TextStyle(
                            fontSize: 16,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF222222),
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 32),
          Row(
            children: [
              if (currentQuestion > 0)
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        currentQuestion--;
                      });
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
                    child: const Text(
                      'Anterior',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              if (currentQuestion > 0) const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: selectedAnswer != null && !isSubmitting
                      ? () {
                          if (currentQuestion < questions.length - 1) {
                            setState(() {
                              currentQuestion++;
                            });
                          } else {
                            // Última pergunta - envia automaticamente
                            _submitQuiz();
                          }
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        selectedAnswer != null ? Colors.black : Colors.grey,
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
                            color: selectedAnswer != null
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
    // Obtém os dados necessários do resultData (resposta da API)
    final data = resultData;

    // Obtém aproveitamento de forma robusta - busca em múltiplas fontes
    String aproveitamento = '0.0';

    // Tenta obter aproveitamento de várias fontes possíveis
    dynamic aproveitamentoRaw = data?['aproveitamento'] ??
        data?['aproveitamento_percentual'] ??
        data?['percentual_acerto'] ??
        data?['aproveitamento_porcentual'];

    // Se não encontrou diretamente, tenta calcular a partir de corretas/total
    if (aproveitamentoRaw == null && data != null) {
      final totalCorretas = data['total_corretas'];
      final totalPerguntas = data['total_perguntas'];
      if (totalCorretas != null && totalPerguntas != null) {
        try {
          final corretas = totalCorretas is num
              ? totalCorretas.toDouble()
              : double.tryParse(totalCorretas.toString());
          final total = totalPerguntas is num
              ? totalPerguntas.toDouble()
              : double.tryParse(totalPerguntas.toString());
          if (corretas != null && total != null && total > 0) {
            aproveitamentoRaw = (corretas / total) * 100;
          }
        } catch (e) {
          debugPrint('Erro ao calcular aproveitamento: $e');
        }
      }
    }

    // Converte para string formatada
    if (aproveitamentoRaw != null) {
      try {
        if (aproveitamentoRaw is num) {
          aproveitamento = aproveitamentoRaw.toStringAsFixed(1);
        } else if (aproveitamentoRaw is String) {
          final parsed = double.tryParse(aproveitamentoRaw);
          aproveitamento = parsed?.toStringAsFixed(1) ?? '0.0';
        }
      } catch (e) {
        debugPrint('Erro ao processar aproveitamento: $e');
      }
    }

    // Obtém nome da formação (pode vir do quizData ou widget)
    final formacaoNome = quizData?['formacao_nome']?.toString() ??
        resultData?['formacao_nome']?.toString() ??
        widget.formacaoNome;

    // Obtém a data de início (pode estar no quizData, resultData ou dados da formação)
    String? dataInicio;
    final dataInicioRaw = quizData?['data_inicio'] ??
        resultData?['data_inicio'] ??
        quizData?['created_at'];
    if (dataInicioRaw != null) {
      try {
        final date = DateTime.parse(dataInicioRaw.toString());
        dataInicio = DateFormat('d/MMM/yyyy', 'pt_PT').format(date);
      } catch (e) {
        debugPrint('Erro ao processar data de início: $e');
      }
    }

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Botão voltar
              Padding(
                padding: const EdgeInsets.only(top: 20, bottom: 0),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    if (widget.onQuizCompleted != null) {
                      widget.onQuizCompleted!();
                    }
                    Navigator.of(context).pop(true);
                  },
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
              ),

              // Título e data
              const Text(
                'Certificado do Curso',
                style: TextStyle(
                  fontSize: 35,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF222222),
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formacaoNome,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF222222),
                  fontFamily: 'Inter',
                ),
              ),
              if (dataInicio != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Iniciado em $dataInicio',
                  style: const TextStyle(
                    fontSize: 18,
                    color: Color(0xFF888888),
                    fontFamily: 'Inter',
                  ),
                ),
              ],

              const SizedBox(height: 48),

              // Ícone de check verde
              Center(
                child: Image.asset(
                  'assets/images/60-Checked.png',
                  width: 120,
                  height: 120,
                ),
              ),

              const SizedBox(height: 32),

              // Mensagem de parabéns
              const Center(
                child: Text(
                  'Parabéns!',
                  style: TextStyle(
                    fontSize: 35,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF222222),
                    fontFamily: 'Inter',
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Texto com porcentagem em verde
              Center(
                child: Text.rich(
                  TextSpan(
                    text: 'Você acertou ',
                    style: const TextStyle(
                      fontSize: 18,
                      color: Color(0xFF888888),
                      fontFamily: 'Inter',
                    ),
                    children: [
                      TextSpan(
                        text: '$aproveitamento%',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF4CAF50),
                          fontFamily: 'Inter',
                        ),
                      ),
                      const TextSpan(
                        text: ' das respostas',
                        style: TextStyle(
                          fontSize: 18,
                          color: Color(0xFF888888),
                          fontFamily: 'Inter',
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 48),

              // Seção Instruções
              const Text(
                'Instruções',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF222222),
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Concluíste o quiz com sucesso! As tuas moedas já foram creditadas e, se aplicável, o teu certificado está disponível.',
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF888888),
                  height: 1.5,
                  fontFamily: 'Inter',
                ),
              ),

              const SizedBox(height: 48),

              // Botão amarelo "Ver certificado"
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (widget.onQuizCompleted != null) {
                      widget.onQuizCompleted!();
                    }
                    Navigator.of(context).pop(true);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD700),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Ver certificado',
                    style: TextStyle(
                      color: Color(0xFF222222),
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              ),
            ],
          ),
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
                  'confetti_formacao_${DateTime.now().millisecondsSinceEpoch}'),
              gaplessPlayback: true,
            ),
          ),
      ],
    );
  }

  Widget _buildErrorStep() {
    // Obtém os dados necessários do resultData (resposta da API)
    final data = resultData;

    // Debug: imprime os dados recebidos para verificar estrutura
    debugPrint('═══════════════════════════════════════════');
    debugPrint('🔍 DADOS RECEBIDOS NA TELA DE ERRO');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('resultData: $data');
    if (data != null) {
      debugPrint('Keys disponíveis: ${data.keys.toList()}');
      debugPrint('aproveitamento: ${data['aproveitamento']}');
      debugPrint(
          'aproveitamento_percentual: ${data['aproveitamento_percentual']}');
      debugPrint('percentual_acerto: ${data['percentual_acerto']}');
      debugPrint('total_corretas: ${data['total_corretas']}');
      debugPrint('total_perguntas: ${data['total_perguntas']}');
    }
    debugPrint('═══════════════════════════════════════════');

    // Obtém aproveitamento de forma robusta - busca em múltiplas fontes
    String aproveitamento = '0.0';

    // Tenta obter aproveitamento de várias fontes possíveis
    dynamic aproveitamentoRaw = data?['aproveitamento'] ??
        data?['aproveitamento_percentual'] ??
        data?['percentual_acerto'] ??
        data?['aproveitamento_porcentual'];

    // Se não encontrou diretamente, tenta calcular a partir de corretas/total
    if (aproveitamentoRaw == null && data != null) {
      final totalCorretas = data['total_corretas'];
      final totalPerguntas = data['total_perguntas'];
      if (totalCorretas != null && totalPerguntas != null) {
        try {
          final corretas = totalCorretas is num
              ? totalCorretas.toDouble()
              : double.tryParse(totalCorretas.toString());
          final total = totalPerguntas is num
              ? totalPerguntas.toDouble()
              : double.tryParse(totalPerguntas.toString());
          if (corretas != null && total != null && total > 0) {
            aproveitamentoRaw = (corretas / total) * 100;
          }
        } catch (e) {
          debugPrint('Erro ao calcular aproveitamento: $e');
        }
      }
    }

    // Converte para string formatada
    if (aproveitamentoRaw != null) {
      try {
        if (aproveitamentoRaw is num) {
          aproveitamento = aproveitamentoRaw.toStringAsFixed(1);
        } else if (aproveitamentoRaw is String) {
          final parsed = double.tryParse(aproveitamentoRaw);
          aproveitamento = parsed?.toStringAsFixed(1) ?? '0.0';
        }
      } catch (e) {
        debugPrint('Erro ao processar aproveitamento: $e');
      }
    }

    debugPrint('📊 Aproveitamento final: $aproveitamento%');

    // Obtém nome da formação (pode vir do quizData ou widget)
    final formacaoNome = quizData?['formacao_nome']?.toString() ??
        resultData?['formacao_nome']?.toString() ??
        widget.formacaoNome;

    // Obtém a data de início (pode estar no quizData, resultData ou dados da formação)
    String? dataInicio;
    final dataInicioRaw = quizData?['data_inicio'] ??
        resultData?['data_inicio'] ??
        quizData?['created_at'];
    if (dataInicioRaw != null) {
      try {
        final date = DateTime.parse(dataInicioRaw.toString());
        dataInicio = DateFormat('d/MMM/yyyy', 'pt_PT').format(date);
      } catch (e) {
        debugPrint('Erro ao processar data de início: $e');
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Botão voltar
          Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 0),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                if (widget.onQuizCompleted != null) {
                  widget.onQuizCompleted!();
                }
                Navigator.of(context).pop(true);
              },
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
          ),

          // Título e data
          const Text(
            'Certificado do Curso',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Color(0xFF222222),
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formacaoNome,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Color(0xFF222222),
              fontFamily: 'Inter',
            ),
          ),
          if (dataInicio != null) ...[
            const SizedBox(height: 8),
            Text(
              'Iniciado em $dataInicio',
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF888888),
                fontFamily: 'Inter',
              ),
            ),
          ],

          const SizedBox(height: 48),

          // Ícone de cancelar vermelho
          Center(
            child: SvgPicture.asset(
              'assets/images/cancel 1.svg',
              width: 120,
              height: 120,
            ),
          ),

          const SizedBox(height: 32),

          // Mensagem "Tente outra vez"
          const Center(
            child: Text(
              'Tente outra vez',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                color: Color(0xFF222222),
                fontFamily: 'Inter',
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Texto com porcentagem em vermelho
          Center(
            child: Text.rich(
              TextSpan(
                text: 'Você acertou ',
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF888888),
                  fontFamily: 'Inter',
                ),
                children: [
                  TextSpan(
                    text: '$aproveitamento%',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFE53935),
                      fontFamily: 'Inter',
                    ),
                  ),
                  const TextSpan(
                    text: ' das respostas',
                    style: TextStyle(
                      fontSize: 16,
                      color: Color(0xFF888888),
                      fontFamily: 'Inter',
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 48),

          // Seção Instruções
          const Text(
            'Instruções',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF222222),
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Não atingiste a pontuação mínima desta vez. Revê o conteúdo do curso e volta a tentar numa próxima oportunidade.',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF888888),
              height: 1.5,
              fontFamily: 'Inter',
            ),
          ),

          const SizedBox(height: 48),

          // Botão preto "Tentar Novamente"
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _reiniciarQuiz,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                padding: const EdgeInsets.symmetric(vertical: 20),
                elevation: 0,
              ),
              child: const Text(
                'Tentar Novamente',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: _buildStepContent(),
      ),
    );
  }
}
