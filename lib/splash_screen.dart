import 'package:flutter/material.dart';
import 'package:carris_motorista/services/preferences_service.dart';
import 'package:carris_motorista/login/login_page.dart';
import 'package:carris_motorista/home/main_navigation.dart';
import 'package:carris_motorista/api/auth_service.dart';
import 'package:http/http.dart' as http;

class SplashScreen extends StatefulWidget {
  final PreferencesService preferencesService;

  const SplashScreen({Key? key, required this.preferencesService})
      : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    // Aguarda um tempo mínimo para mostrar o splash
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;

    // Primeiro verifica se está marcado como logado
    final bool isLoggedIn = await widget.preferencesService.getIsLoggedIn();

    if (!isLoggedIn) {
      // Se não está marcado como logado, vai direto para login
      _navigateToLogin();
      return;
    }

    // Se está marcado como logado, valida o token com a API
    try {
      final authService = AuthService(http.Client(), widget.preferencesService);
      final token = await authService.getSavedToken();

      if (token == null || token.isEmpty) {
        // Não há token salvo, limpa dados e vai para login
        await widget.preferencesService.setLoggedIn(false);
        _navigateToLogin();
        return;
      }

      // Valida o token com a API
      final validateResponse = await authService.validateToken(token);

      if (validateResponse == null || !validateResponse['success']) {
        // Token inválido ou expirado, limpa dados e vai para login
        await widget.preferencesService.setLoggedIn(false);
        await widget.preferencesService.clearUserData();
        _navigateToLogin();
        return;
      }

      // Token válido, pode entrar no app
      _navigateToHome();
    } catch (e) {
      // Em caso de erro na validação, vai para login
      await widget.preferencesService.setLoggedIn(false);
      _navigateToLogin();
    }
  }

  void _navigateToHome() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => const MainNavigation(),
      ),
    );
  }

  void _navigateToLogin() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/logo_splash.png',
              width: 200,
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(
                  Color.fromARGB(255, 225, 225, 226)),
            ),
          ],
        ),
      ),
    );
  }
}
