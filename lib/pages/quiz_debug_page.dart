import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

/// Página de debug para visualizar todas as telas finais de quiz
/// Permite acessar e editar as telas sem precisar completar um quiz
class QuizDebugPage extends StatelessWidget {
  const QuizDebugPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Debug - Telas Finais Quiz',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
            fontFamily: 'Inter',
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quizzes de Interações',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF222222),
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 16),
            _buildDebugCard(
              context,
              'Tela Final - Quiz Interação (Sucesso)',
              'Visualiza a tela de confirmação após completar um quiz de interação com sucesso.',
              Icons.check_circle,
              Colors.green,
              () => _openQuizInteracaoSuccess(context),
            ),
            const SizedBox(height: 24),
            const Text(
              'Quizzes de Formação',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF222222),
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 16),
            _buildDebugCard(
              context,
              'Tela Final - Quiz Formação (Sucesso)',
              'Visualiza a tela de confirmação após completar um quiz de formação com sucesso (atingiu mínimo).',
              Icons.check_circle,
              Colors.green,
              () => _openFormacaoQuizSuccess(context),
            ),
            const SizedBox(height: 12),
            _buildDebugCard(
              context,
              'Tela Final - Quiz Formação (Erro)',
              'Visualiza a tela de erro quando não atingiu o mínimo necessário no quiz de formação.',
              Icons.error_outline,
              Colors.orange,
              () => _openFormacaoQuizError(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDebugCard(
    BuildContext context,
    String title,
    String description,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE0E0E0)),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF222222),
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF888888),
                      fontFamily: 'Inter',
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: Color(0xFFCCCCCC),
            ),
          ],
        ),
      ),
    );
  }

  /// Abre a tela final de sucesso do quiz de interação
  void _openQuizInteracaoSuccess(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const _QuizInteracaoSuccessDebugPage(),
      ),
    );
  }

  /// Abre a tela final de sucesso do quiz de formação
  void _openFormacaoQuizSuccess(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const _FormacaoQuizSuccessDebugPage(),
      ),
    );
  }

  /// Abre a tela de erro do quiz de formação
  void _openFormacaoQuizError(BuildContext context) {
    // Para mostrar a tela de erro, precisamos criar um estado customizado
    // Vou criar uma página wrapper que força o estado de erro
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const _FormacaoQuizErrorDebugPage(),
      ),
    );
  }
}

/// Página wrapper para mostrar a tela de erro do quiz de formação
class _FormacaoQuizErrorDebugPage extends StatefulWidget {
  const _FormacaoQuizErrorDebugPage();

  @override
  State<_FormacaoQuizErrorDebugPage> createState() =>
      _FormacaoQuizErrorDebugPageState();
}

class _FormacaoQuizErrorDebugPageState
    extends State<_FormacaoQuizErrorDebugPage> {
  @override
  void initState() {
    super.initState();
    // Força o estado para mostrar a tela de erro após um pequeno delay
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: _buildErrorStep(),
      ),
    );
  }

  Widget _buildErrorStep() {
    // Dados mock para a tela de erro
    final aproveitamento = '70.5';
    final formacaoNome = 'Comunicação Pessoal';
    final dataInicio =
        DateFormat('d/MMM/yyyy', 'pt_PT').format(DateTime(2024, 11, 6));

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
              onTap: () => Navigator.pop(context),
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
              fontSize: 25,
              fontWeight: FontWeight.w700,
              color: Color(0xFF222222),
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Iniciado em $dataInicio',
            style: const TextStyle(
              fontSize: 18,
              color: Color(0xFF888888),
              fontFamily: 'Inter',
            ),
          ),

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
                fontSize: 35,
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
                      color: Color(0xFFE53935),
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
              onPressed: () {
                // Simula tentar novamente - apenas fecha e mostra mensagem
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                        'Modo debug: Função "Tentar Novamente" desabilitada'),
                  ),
                );
              },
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
}

/// Página de debug para visualizar a tela final de sucesso do quiz de interação
class _QuizInteracaoSuccessDebugPage extends StatefulWidget {
  const _QuizInteracaoSuccessDebugPage();

  @override
  State<_QuizInteracaoSuccessDebugPage> createState() =>
      _QuizInteracaoSuccessDebugPageState();
}

class _QuizInteracaoSuccessDebugPageState
    extends State<_QuizInteracaoSuccessDebugPage> {
  String _selectedGifPath = 'assets/images/animacao.gif';
  bool showConfetti = true;

  @override
  void initState() {
    super.initState();
    _selectRandomGif();
    // Remove o confetti após 3 segundos
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => showConfetti = false);
      }
    });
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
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
                            'assets/images/estela.png',
                            width: 24,
                            height: 24,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            '+50',
                            style: TextStyle(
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
                                  'assets/images/estela.png',
                                  width: 16,
                                  height: 16,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Quiz de Teste',
                        style: TextStyle(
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
                    'confetti_quiz_debug_${DateTime.now().millisecondsSinceEpoch}'),
                gaplessPlayback: true,
              ),
            ),
        ],
      ),
    );
  }
}

/// Página de debug para visualizar a tela final de sucesso do quiz de formação
class _FormacaoQuizSuccessDebugPage extends StatefulWidget {
  const _FormacaoQuizSuccessDebugPage();

  @override
  State<_FormacaoQuizSuccessDebugPage> createState() =>
      _FormacaoQuizSuccessDebugPageState();
}

class _FormacaoQuizSuccessDebugPageState
    extends State<_FormacaoQuizSuccessDebugPage> {
  String _selectedGifPath = 'assets/images/animacao.gif';
  bool showConfetti = true;

  @override
  void initState() {
    super.initState();
    _selectRandomGif();
    // Remove o confetti após 3 segundos
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => showConfetti = false);
      }
    });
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

  @override
  Widget build(BuildContext context) {
    final aproveitamento = '84.5';
    final formacaoNome = 'Formação de Teste';
    final dataInicio =
        DateFormat('d/MMM/yyyy', 'pt_PT').format(DateTime(2024, 11, 6));

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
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
                      onTap: () => Navigator.pop(context),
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
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF222222),
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Iniciado em $dataInicio',
                    style: const TextStyle(
                      fontSize: 18,
                      color: Color(0xFF888888),
                      fontFamily: 'Inter',
                    ),
                  ),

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
                      onPressed: () => Navigator.pop(context),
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
                      'confetti_formacao_debug_${DateTime.now().millisecondsSinceEpoch}'),
                  gaplessPlayback: true,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
