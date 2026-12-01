import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CourseEnrollSuccessPage extends StatefulWidget {
  final VoidCallback? onClose;
  final VoidCallback? onGoToMyCourses;
  final Function(int)? onNavigate;
  final Key gifKey;
  final String? courseName;
  const CourseEnrollSuccessPage({
    Key? key,
    this.onClose,
    this.onGoToMyCourses,
    this.onNavigate,
    required this.gifKey,
    this.courseName,
  }) : super(key: key);

  @override
  State<CourseEnrollSuccessPage> createState() =>
      _CourseEnrollSuccessPageState();
}

class _CourseEnrollSuccessPageState extends State<CourseEnrollSuccessPage> {
  late final String _selectedGifPath;

  @override
  void initState() {
    super.initState();
    final timestamp = DateTime.now().millisecondsSinceEpoch;

    // Lista de GIFs com nomes diferentes (mesmo arquivo, nomes diferentes)
    final List<String> gifPaths = [
      'assets/images/animacao.gif',
      'assets/images/animacao1.gif',
      'assets/images/animacao2.gif',
      'assets/images/animacao3.gif',
      'assets/images/animacao4.gif',
    ];

    // Limpa TODO o cache de imagens antes de selecionar
    debugPrint('🧹 Limpando cache completo de imagens...');
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    // Limpa cache específico de cada GIF
    for (var path in gifPaths) {
      PaintingBinding.instance.imageCache.evict(AssetImage(path));
      debugPrint('🗑️ Cache limpo para: $path');
    }

    // Seleciona um GIF aleatório
    final random = Random().nextInt(gifPaths.length);
    _selectedGifPath = gifPaths[random];

    // Extrai apenas o nome do arquivo
    final gifFileName = _selectedGifPath.split('/').last;

    debugPrint('═══════════════════════════════════════════');
    debugPrint('🚀 Course Success - GIF será executado!');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('📂 Caminho completo: $_selectedGifPath');
    debugPrint('📄 Nome do arquivo: $gifFileName');
    debugPrint('🎲 Índice selecionado: $random de ${gifPaths.length}');
    debugPrint('⏰ Timestamp: $timestamp');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('✨ EXECUTANDO: $gifFileName');
    debugPrint('═══════════════════════════════════════════');
  }

  @override
  void dispose() {
    // Restaura a barra de status padrão quando sair da página
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Personaliza a barra de status com cor amarela
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFFFD600),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFFFD600),
      body: Container(
        height: MediaQuery.of(context).size.height,
        width: MediaQuery.of(context).size.width,
        color: const Color(0xFFFFD600),
        child: SafeArea(
          top: false,
          child: Stack(
            children: [
              // GIF de animação cobrindo toda a tela
              Positioned.fill(
                child: Image.asset(
                  _selectedGifPath,
                  fit: BoxFit.cover,
                  key: ValueKey(
                      'course_${DateTime.now().millisecondsSinceEpoch}'),
                ),
              ),
              // Conteúdo sobreposto - posicionado para cobrir toda a tela
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.only(
                      top: MediaQuery.of(context).padding.top + 20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Image.asset(
                          'assets/images/Image_Icon.png',
                          width: 90,
                          height: 90,
                        ),
                      ),
                      const SizedBox(height: 40),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            widget.courseName != null
                                ? 'A sua inscrição no ${widget.courseName} está concluída. Bons estudos!'
                                : 'A sua inscrição no curso está concluída. Bons estudos!',
                            textAlign: TextAlign.left,
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF222222),
                              fontFamily: 'Inter',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: const Text(
                          'No fim de todas as aulas, poderá ganhar moedas e terá acesso ao Quiz do curso. Nesta estapa final, poderá ganhar moedas adicionais e, quando aplicável, obter o certificado.',
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontSize: 15,
                            color: Color(0xFF222222),
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                      const SizedBox(height: 40),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () {
                              // Volta para a tela anterior
                              Navigator.of(context).pop();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(28),
                              ),
                              elevation: 0,
                            ),
                            child: const Text(
                              'Fechar',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: GestureDetector(
                          onTap: () {
                            // Fecha todas as telas até o MainNavigation e navega para Meus Cursos
                            Navigator.of(context).popUntil((route) => route.isFirst);
                            widget.onNavigate?.call(13);
                          },
                          child: const Text(
                            'Aceder aos Meus Cursos',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              fontFamily: 'Inter',
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Botão de fechar no topo direito
              Positioned(
                top: MediaQuery.of(context).padding.top + 20,
                right: 24,
                child: GestureDetector(
                  onTap: () {
                    // Volta para a tela anterior
                    Navigator.of(context).pop();
                  },
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child:
                        const Icon(Icons.close, color: Colors.black, size: 28),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
