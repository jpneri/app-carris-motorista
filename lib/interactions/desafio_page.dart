import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../api/desafio_service.dart';
import '../api/auth_service.dart';
import '../services/global_refresh_service.dart';

class DesafioPage extends StatefulWidget {
  final Function(int)? onNavigate;
  final String desafioId;
  final String? pontos;
  final String? valueIcon;
  final String? titulo;
  final String? subtitulo;
  final String? descricao; // Descrição do desafio
  final String? imagemUrl; // URL da imagem do desafio
  final String? instrucoes; // Instruções do desafio

  const DesafioPage({
    super.key,
    this.onNavigate,
    required this.desafioId,
    this.pontos,
    this.valueIcon,
    this.titulo,
    this.subtitulo,
    this.descricao,
    this.imagemUrl,
    this.instrucoes,
  });

  @override
  State<DesafioPage> createState() => _DesafioPageState();
}

class _DesafioPageState extends State<DesafioPage> {
  int currentStep = 0; // 0 = preview, 1+ = perguntas, último = confirmação
  int currentQuestion = 0;
  bool showConfetti = false;
  bool isLoading = false;
  bool isSubmitting = false;
  Map<String, dynamic>? desafioData;
  Map<String, dynamic> answers = {}; // Armazena as respostas
  Map<String, File?> uploadedFiles = {}; // Armazena arquivos enviados
  bool isRespondido = false; // Indica se o desafio já foi respondido
  String _selectedGifPath =
      'assets/images/animacao.gif'; // Inicializa com um valor padrão
  final Map<String, TextEditingController> _textControllers = {};
  final ImagePicker _picker = ImagePicker();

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
      final desafioService = DesafioService(http.Client(), authService);
      final desafioIdInt = int.tryParse(widget.desafioId);

      if (desafioIdInt != null) {
        final data = await desafioService.getDesafioPerguntas(desafioIdInt);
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
  /// Sempre chamado após enviar resposta de desafio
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

  Future<void> _loadDesafioDetails() async {
    setState(() => isLoading = true);

    try {
      final authService = AuthService(http.Client());
      final desafioService = DesafioService(http.Client(), authService);

      final desafioIdInt = int.tryParse(widget.desafioId);
      if (desafioIdInt == null) {
        setState(() => isLoading = false);
        return;
      }

      final data = await desafioService.getDesafioPerguntas(desafioIdInt);

      if (data != null) {
        setState(() {
          desafioData = data;
          isRespondido = data['respondido'] == true;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('❌ ERRO AO CARREGAR DESAFIO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Desafio ID: ${widget.desafioId}');
      debugPrint('❌ Erro: $e');
      debugPrint('═══════════════════════════════════════════');
      setState(() => isLoading = false);
    }
  }

  bool _canAdvanceQuestion() {
    if (desafioData == null) return false;

    final questions = desafioData!['perguntas'] as List;
    if (currentQuestion >= questions.length) return true;

    final question = questions[currentQuestion] as Map<String, dynamic>;
    final isRequired = (question['obrigatoria'] as int? ?? 0) == 1;
    final questionId = question['id'].toString();
    final tipo = question['tipo'] as String;

    // Se não é obrigatória, pode avançar mesmo sem resposta
    if (!isRequired) return true;

    // Se é obrigatória, precisa ter resposta
    if (tipo == 'upload_documento') {
      return uploadedFiles.containsKey(questionId) &&
          uploadedFiles[questionId] != null;
    } else if (tipo == 'avaliacao_qualidade' || tipo == 'avaliacao_dificuldade') {
      // Para avaliações, verifica se há um valor int selecionado
      return answers.containsKey(questionId) &&
          answers[questionId] != null &&
          answers[questionId] is int;
    } else {
      return answers.containsKey(questionId) &&
          answers[questionId] != null &&
          answers[questionId]!.toString().isNotEmpty;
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

  Future<void> _pickImage(int questionId) async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        setState(() {
          uploadedFiles[questionId.toString()] = File(image.path);
        });
      }
    } catch (e) {
      // Ignora erros silenciosamente
    }
  }

  Future<void> _submitDesafio() async {
    setState(() => isSubmitting = true);

    try {
      if (desafioData == null) {
        setState(() => isSubmitting = false);
        return;
      }

      final authService = AuthService(http.Client());
      final desafioService = DesafioService(http.Client(), authService);

      final desafioIdInt = int.parse(widget.desafioId);

      // Formata as respostas no formato da API
      final Map<String, dynamic> respostas = {};
      answers.forEach((questionId, answer) {
        respostas[questionId] = answer;
      });

      // Para perguntas de upload, não adiciona nada nas respostas
      // Os arquivos serão enviados via multipart/form-data

      debugPrint('');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📤 ENVIANDO RESPOSTAS DO DESAFIO');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🆔 Desafio ID: $desafioIdInt');
      debugPrint('');

      // Mostra todas as perguntas do desafio
      final perguntas = desafioData!['perguntas'] as List;
      debugPrint('📋 PERGUNTAS DO DESAFIO (${perguntas.length} total):');
      for (var i = 0; i < perguntas.length; i++) {
        final pergunta = perguntas[i] as Map<String, dynamic>;
        final perguntaId = pergunta['id'].toString();
        final perguntaTexto = pergunta['pergunta'] as String;
        final isObrigatoria = (pergunta['obrigatoria'] as int? ?? 0) == 1;
        final tipo = pergunta['tipo'] as String;

        final temResposta = respostas.containsKey(perguntaId);
        final temArquivo = uploadedFiles.containsKey(perguntaId) &&
            uploadedFiles[perguntaId] != null;
        final respondida = temResposta || temArquivo;

        debugPrint('   ${i + 1}. ID: $perguntaId');
        debugPrint('      Pergunta: "$perguntaTexto"');
        debugPrint('      Tipo: $tipo');
        debugPrint('      Obrigatória: ${isObrigatoria ? "SIM ⚠️" : "NÃO"}');
        debugPrint('      Respondida: ${respondida ? "✅ SIM" : "❌ NÃO"}');

        if (temResposta) {
          final resposta = respostas[perguntaId];
          if (resposta is List) {
            debugPrint('      Resposta: [${resposta.join(", ")}]');
          } else {
            debugPrint('      Resposta: "$resposta"');
          }
        }

        if (temArquivo) {
          final arquivo = uploadedFiles[perguntaId]!;
          debugPrint('      Arquivo: ${arquivo.path.split("/").last}');
          try {
            final tamanho = await arquivo.length();
            debugPrint(
                '      Tamanho: ${(tamanho / 1024).toStringAsFixed(2)} KB');
          } catch (e) {
            debugPrint('      Tamanho: (erro ao obter)');
          }
        }

        if (isObrigatoria && !respondida) {
          debugPrint(
              '      ⚠️⚠️⚠️ PERGUNTA OBRIGATÓRIA NÃO RESPONDIDA! ⚠️⚠️⚠️');
        }
        debugPrint('');
      }

      debugPrint('📤 RESUMO DO ENVIO:');
      debugPrint('   Total de perguntas: ${perguntas.length}');
      debugPrint(
          '   Perguntas respondidas: ${respostas.length + uploadedFiles.values.where((f) => f != null).length}');
      debugPrint('   Respostas de texto: ${respostas.length}');
      debugPrint(
          '   Arquivos: ${uploadedFiles.values.where((f) => f != null).length}');
      debugPrint('');
      debugPrint('📦 PAYLOAD DETALHADO:');
      debugPrint('   Respostas JSON: ${json.encode(respostas)}');
      if (uploadedFiles.isNotEmpty) {
        debugPrint('   Arquivos:');
        uploadedFiles.forEach((perguntaId, arquivo) {
          if (arquivo != null) {
            debugPrint(
                '      - Pergunta $perguntaId: ${arquivo.path.split("/").last}');
          }
        });
      }
      debugPrint('═══════════════════════════════════════════');

      final result = await desafioService.submitDesafioRespostas(
        desafioIdInt,
        respostas,
        uploadedFiles.isNotEmpty ? uploadedFiles : null,
      );

      if (result == null) {
        debugPrint('═══════════════════════════════════════════');
        debugPrint('❌ ERRO AO ENVIAR RESPOSTAS DO DESAFIO');
        debugPrint('═══════════════════════════════════════════');
        debugPrint('🆔 Desafio ID: $desafioIdInt');
        debugPrint('📤 O QUE ENVIAMOS:');
        debugPrint('   Respostas: ${json.encode(respostas)}');
        debugPrint('   Arquivos: ${uploadedFiles.length} arquivo(s)');
        debugPrint('═══════════════════════════════════════════');
      }

      // Atualiza os pontos do usuário após enviar o desafio
      await _updateUserPoints();

      if (result != null) {
        // Seleciona GIF antes de mostrar confetes
        _selectRandomGif();

        // Mostra tela de sucesso
        setState(() {
          showConfetti = true;
          currentStep = 2; // Vai para confirmação (sucesso)
          isSubmitting = false;
        });

        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() => showConfetti = false);
          }
        });
      } else {
        setState(() => isSubmitting = false);
      }
    } catch (e) {
      // Atualiza os pontos mesmo em caso de erro (pode ter sido enviado parcialmente)
      await _updateUserPoints();
      setState(() => isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
      return _buildInitialStep();
    } else if (currentStep == 2) {
      return _buildConfirmationStep();
    } else {
      return _buildDesafioStep();
    }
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
                              child: Icon(Icons.emoji_events,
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
                              child: Icon(Icons.emoji_events,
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
                  child: Icon(Icons.emoji_events,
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
                    'DESAFIO',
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
                  widget.titulo ?? 'Desafio',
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
                      desafioData?['descricao'] as String? ??
                      desafioData?['subtitulo'] as String? ??
                      widget.subtitulo ??
                      'Complete este desafio e ganhe recompensas especiais.',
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
                      desafioData?['instrucoes'] as String? ??
                      'Responda todas as perguntas obrigatórias. Você pode revisar suas respostas antes de enviar.',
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
                            _loadDesafioDetails().then((_) async {
                              // Atualiza os pontos ao iniciar o desafio
                              await _updateUserPoints();
                              
                              if (mounted &&
                                  desafioData != null &&
                                  !isRespondido) {
                                setState(() {
                                  currentStep = 1;
                                  currentQuestion = 0;
                                  answers = {};
                                  uploadedFiles = {};
                              _clearTextControllers();
                                });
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

  Widget _buildDesafioStep() {
    if (desafioData == null) return Container();

    final questions = desafioData!['perguntas'] as List;
    if (currentQuestion >= questions.length) {
      return _buildConfirmationStep();
    }

    final question = questions[currentQuestion] as Map<String, dynamic>;
    final questionId = question['id'].toString();
    final questionText = question['pergunta'] as String;
    final tipo = question['tipo'] as String;
    final options = question['opcoes'] as List?;
    final selectedAnswer = answers[questionId];
    final isRequired = (question['obrigatoria'] as int? ?? 0) == 1;
    final descricao = question['descricao'] as String?;
    final uploadedFile = uploadedFiles[questionId];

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
                    desafioData!['desafio_nome'] ?? widget.titulo ?? 'Desafio',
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
          if (tipo == 'texto') ...[
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                onChanged: (value) {
                  setState(() {
                    answers[questionId] = value;
                  });
                },
                controller: _getTextController(
                    questionId, selectedAnswer?.toString() ?? ''),
                maxLines: 5,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                inputFormatters: [
                  FilteringTextInputFormatter.deny(RegExp(r'[\u202A-\u202E\u200E-\u200F]')),
                ],
                decoration: InputDecoration(
                  hintText: 'Digite sua resposta...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.black, width: 2),
                  ),
                  contentPadding: const EdgeInsets.all(16),
                ),
              ),
            ),
          ] else if (tipo == 'selecao_unica' && options != null) ...[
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
                      color:
                          isSelected ? Colors.black : const Color(0xFFE0E0E0),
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
          ] else if (tipo == 'selecao_multipla' && options != null) ...[
            ...options.map<Widget>((option) {
              final optionText = option['texto'] as String;
              final currentAnswers = (answers[questionId] as List?) ?? [];
              final isSelected = currentAnswers.contains(optionText);

              return GestureDetector(
                onTap: () {
                  setState(() {
                    final List<String> newAnswers =
                        List<String>.from(currentAnswers);
                    if (isSelected) {
                      newAnswers.remove(optionText);
                    } else {
                      newAnswers.add(optionText);
                    }
                    answers[questionId] = newAnswers;
                  });
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.black : Colors.white,
                    border: Border.all(
                      color:
                          isSelected ? Colors.black : const Color(0xFFE0E0E0),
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
          ] else if (tipo == 'avaliacao_qualidade') ...[
            _buildRateVisualQuestion(question, questionId),
          ] else if (tipo == 'avaliacao_dificuldade') ...[
            _buildRateNumberQuestion(question, questionId),
          ] else if (tipo == 'upload_documento') ...[
            GestureDetector(
              onTap: () => _pickImage(int.parse(questionId)),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFE0E0E0), width: 2),
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.white,
                ),
                child: Column(
                  children: [
                    Icon(
                      uploadedFile != null
                          ? Icons.check_circle
                          : Icons.upload_file,
                      size: 48,
                      color: uploadedFile != null
                          ? Colors.green
                          : const Color(0xFF666666),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      uploadedFile != null
                          ? 'Arquivo selecionado'
                          : 'Toque para selecionar arquivo',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: uploadedFile != null
                            ? Colors.green
                            : const Color(0xFF222222),
                      ),
                    ),
                    if (uploadedFile != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        uploadedFile.path.split('/').last,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF888888),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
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
                            _submitDesafio();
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
                    onTap: () => Navigator.of(context)
                        .popUntil((route) => route.isFirst),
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
                            'DESAFIO',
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
                      desafioData?['desafio_nome'] ?? widget.titulo ?? 'Desafio',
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
                          'Voltar',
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
                  'confetti_desafio_${DateTime.now().millisecondsSinceEpoch}'),
              gaplessPlayback: true,
            ),
          ),
      ],
    );
  }
}
