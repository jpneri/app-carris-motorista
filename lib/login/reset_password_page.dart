import 'dart:async';
import 'package:flutter/material.dart';
import 'package:carris_motorista/theme/colors.dart';
import 'package:carris_motorista/widgets/keyboard_dismissible_page.dart';
import 'package:carris_motorista/login/login_page.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  int _countdown = 30;
  bool _showResendButton = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _showResendButton = false;
    _countdown = 30;

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_countdown > 0) {
          _countdown--;
        } else {
          _showResendButton = true;
          timer.cancel();
        }
      });
    });
  }

  void _resendCode() {
    // Lógica para reenviar o código
    _startTimer();
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardDismissiblePage(
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final isKeyboardVisible =
                MediaQuery.of(context).viewInsets.bottom > 0;
            return Column(
              children: [
                // Área da imagem com gradiente
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: isKeyboardVisible
                      ? constraints.maxHeight * 0.1
                      : constraints.maxHeight * 0.5,
                  width: MediaQuery.of(context).size.width,
                  child: Stack(
                    children: [
                      // Imagem de fundo
                      Image.network(
                        'https://i0.wp.com/diariodotransporte.com.br/wp-content/uploads/2019/03/autocarros.jpg',
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                      // Gradiente sobre a imagem
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.gradientStart.withOpacity(0.9),
                              AppColors.gradientEnd,
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.8],
                          ),
                        ),
                      ),
                      // Botão de voltar
                      Positioned(
                        top: 40,
                        left: 10,
                        child: IconButton(
                          icon:
                              const Icon(Icons.arrow_back, color: Colors.white),
                          onPressed: () {
                            Navigator.pop(context);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                // Resto do conteúdo
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 30, vertical: 40),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      // Sem bordas arredondadas na parte superior
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.2),
                          spreadRadius: 5,
                          blurRadius: 10,
                          offset: const Offset(0, -3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Enviamos instruções de recuperação de palavra-passe para o seu e-mail',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 30),

                        // Instrução e contador
                        if (!_showResendButton)
                          Text.rich(
                            TextSpan(
                              text:
                                  'Não recebeu o e-mail? Verifique o seu filtro de spam ou reenvie-o após ',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w400,
                                color: Colors.black54,
                              ),
                              children: [
                                TextSpan(
                                  text: '$_countdown segundos',
                                  style: const TextStyle(
                                    decoration: TextDecoration.underline,
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black,
                                  ),
                                ),
                                const TextSpan(text: '.'),
                              ],
                            ),
                          ),

                        // Botão de reenvio - apenas quando o contador zerar
                        if (_showResendButton)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Não recebeu o e-mail? Verifique o seu filtro de spam ou reenvie-o.',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: Colors.black54,
                                ),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _resendCode,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.black,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 15),
                                  ),
                                  child: const Text(
                                    'Não recebi o e-mail',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                        // Spacer para empurrar o botão e o link para o Login para baixo
                        const Spacer(),

                        // Link "Voltar para o Login" - sempre visível
                        Center(
                          child: TextButton(
                            onPressed: () {
                              // Navegar para a página de login
                              Navigator.pushAndRemoveUntil(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const LoginPage(),
                                ),
                                (route) =>
                                    false, // Remove todas as rotas anteriores
                              );
                            },
                            child: const Text(
                              'Voltar para o Login',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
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
          },
        ),
      ),
    );
  }
}
