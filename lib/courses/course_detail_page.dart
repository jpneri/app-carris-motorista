import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../api/api_constants.dart';
import '../api/formacao_service.dart';
import '../api/auth_service.dart';
import '../widgets/skeleton_loader.dart';
import 'course_enroll_success_page.dart';

class CourseDetailPage extends StatefulWidget {
  final int formacaoId;
  final Map<String, dynamic>? formacaoData; // Dados já carregados (opcional)
  final Function(int)? onNavigate;

  const CourseDetailPage({
    Key? key,
    required this.formacaoId,
    this.formacaoData,
    this.onNavigate,
  }) : super(key: key);

  @override
  State<CourseDetailPage> createState() => _CourseDetailPageState();
}

class _CourseDetailPageState extends State<CourseDetailPage> {
  Map<String, dynamic>? _formacaoData;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorMessage;
  bool _isInscrito = false; // Indica se o usuário já está inscrito

  @override
  void initState() {
    super.initState();
    // Sempre busca os detalhes para verificar se está inscrito
    _loadFormacao();
  }

  Future<void> _loadFormacao() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      // Tenta primeiro buscar detalhes completos (que inclui informação de inscrição)
      final detalhes = await formacaoService.getFormacaoDetalhes(widget.formacaoId);
      
      if (detalhes != null) {
        final formacao = detalhes['formacao'] as Map<String, dynamic>?;
        final inscricao = detalhes['inscricao'] as Map<String, dynamic>?;
        
        if (formacao != null) {
          setState(() {
            _formacaoData = FormacaoService.convertFormacaoToCardFormat(formacao);
            // Se há inscricao nos detalhes, significa que o usuário já está inscrito
            _isInscrito = inscricao != null;
            _isLoading = false;
          });
          return;
        }
      }

      // Fallback: busca na lista de formações disponíveis
      final formacoes = await formacaoService.getFormacoesDisponiveis();
      Map<String, dynamic>? formacao;

      try {
        formacao = formacoes.firstWhere(
          (f) => f['id'] == widget.formacaoId,
        );
      } catch (e) {
        formacao = null;
      }

      if (formacao != null) {
        setState(() {
          _formacaoData =
              FormacaoService.convertFormacaoToCardFormat(formacao!);
          _isInscrito = false; // Se não encontrou inscrição, não está inscrito
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = 'Formação não encontrada';
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar formação: $e');
      setState(() {
        _errorMessage = 'Erro ao carregar formação';
        _isLoading = false;
      });
    }
  }

  Future<void> _inscreverFormacao() async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final authService = AuthService(http.Client());
      final formacaoService = FormacaoService(http.Client(), authService);

      final result = await formacaoService.inscreverFormacao(widget.formacaoId);

      if (result != null) {
        // Atualiza o estado para refletir que está inscrito
        setState(() {
          _isInscrito = true;
        });
        
        // Sucesso - navegar para página de sucesso
        if (mounted) {
          // Obtém o nome do curso
          final courseName = _formacaoData?['title'] ?? 
                             _formacaoData?['nome'] ?? 
                             widget.formacaoData?['title'] ?? 
                             widget.formacaoData?['nome'];
          
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CourseEnrollSuccessPage(
                onClose: () {
                  Navigator.of(context).pop(); // Fecha sucesso
                  Navigator.of(context).pop(); // Fecha detalhes
                },
                onGoToMyCourses: () {
                  Navigator.of(context).pop(); // Fecha sucesso
                  Navigator.of(context).pop(); // Fecha detalhes
                  widget.onNavigate?.call(13); // Navega para Meus Cursos
                },
                onNavigate: widget.onNavigate,
                gifKey: UniqueKey(),
                courseName: courseName,
              ),
            ),
          );
        }
      } else {
        // Erro
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao se inscrever na formação'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Erro ao inscrever: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao se inscrever na formação'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String? _getImageUrl(String? imagem) {
    if (imagem == null) return null;
    if (imagem.startsWith('http')) return imagem;
    return '${ApiConstants.baseUrl}/$imagem';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const FullScreenSkeleton();
    }

    if (_errorMessage != null || _formacaoData == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _errorMessage ?? 'Formação não encontrada',
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Voltar'),
              ),
            ],
          ),
        ),
      );
    }

    final curso = _formacaoData!;
    final imageUrl = _getImageUrl(curso['image'] as String?);

    // Debug: mostra dados que serão exibidos
    debugPrint('');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('📋 EXIBINDO DETALHES DA FORMAÇÃO');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('ID: ${curso['id']}');
    debugPrint('Título: ${curso['title']}');
    debugPrint('Moeda: ${curso['moeda']}');
    debugPrint('Points: ${curso['points']}');
    debugPrint('ValueIcon: ${curso['valueIcon']}');
    debugPrint('═══════════════════════════════════════════');

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Header com imagem de fundo full screen
          Container(
            height: 300,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Imagem de fundo full screen
                if (imageUrl != null)
                  Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: const Color(0xFFF0F0F0),
                        child: const Center(
                          child: Icon(Icons.image,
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
                else
                  Container(
                    color: const Color(0xFFF0F0F0),
                    child: const Center(
                      child:
                          Icon(Icons.image, size: 64, color: Color(0xFFCCCCCC)),
                    ),
                  ),
                // Gradiente escuro na parte inferior
                if (imageUrl != null)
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
                              curso['valueIcon'] as String? ??
                                  'assets/images/estela.png',
                              width: 24,
                              height: 24,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${curso['points']}',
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
              ],
            ),
          ),
          // Conteúdo principal
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 32),

                  // Badge
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      'FORMAÇÃO',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Título
                  Text(
                    curso['title'] ?? '',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF222222),
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Duração
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF3FE),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.access_time,
                            size: 16, color: Color(0xFF3D8FEF)),
                        const SizedBox(width: 4),
                        Text(
                          curso['duration'] ?? '',
                          style: const TextStyle(
                            fontSize: 15,
                            color: Color(0xFF3D8FEF),
                            fontWeight: FontWeight.w500,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Descrição
                  const Text(
                    'Descrição',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF222222),
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    curso['descricao'] ?? 'Descrição não disponível.',
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF888888),
                      fontFamily: 'Inter',
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Instruções
                  if (curso['instrucoes'] != null) ...[
                    const Text(
                      'Instruções',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF222222),
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      curso['instrucoes'] ?? '',
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFF888888),
                        fontFamily: 'Inter',
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Botão
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isInscrito
                          ? () {
                              // Se já está inscrito, navega para meus cursos
                              widget.onNavigate?.call(13);
                              Navigator.pop(context);
                            }
                          : (_isSubmitting ? null : _inscreverFormacao),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isInscrito
                            ? const Color(0xFF666666)
                            : Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        elevation: 0,
                      ),
                      child: _isSubmitting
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
                              _isInscrito ? 'Já Inscrito' : 'Inscrever-se',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Inter',
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
