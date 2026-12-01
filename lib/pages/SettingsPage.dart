import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import 'support_page.dart';
import 'dart:ui';
import '../login/login_page.dart';
import '../api/auth_service.dart';
import '../notifications/notification_settings_page.dart';

class SettingsPage extends StatefulWidget {
  final Function(int)? onNavigate;
  const SettingsPage({super.key, this.onNavigate});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF4F4F4),
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Barra superior com perfil, logo e notificações
            Container(
              padding: const EdgeInsets.only(top: 30),
              color: const Color(0xFFF4F4F4),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () {
                        widget.onNavigate?.call(4);
                      },
                      child: const CircleAvatar(
                        radius: 20,
                        backgroundColor: Color(0xFFFFC27D),
                        child: Icon(Icons.person, color: Color(0xFFA62100)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'NÍVEL 1',
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF666666)),
                    ),
                    const Spacer(),
                    Row(
                      children: const [
                        UserPointsDisplay(
                          textColor: Color(0xFF333333),
                        ),
                      ],
                    ),
                    const SizedBox(width: 30),
                    NotificationIcon(onNavigate: widget.onNavigate),
                  ],
                ),
              ),
            ),
            // Título da página
            Container(
              padding: const EdgeInsets.only(
                  left: 12, right: 12, top: 12, bottom: 8),
              color: Colors.white,
              child: Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (widget.onNavigate != null) {
                          widget.onNavigate?.call(4);
                        } else {
                          Navigator.pop(context);
                        }
                      },
                      borderRadius: BorderRadius.circular(24),
                      child: Padding(
                        padding: const EdgeInsets.all(6.0),
                        child: Icon(Icons.arrow_back_ios_new,
                            color: Colors.black, size: 24),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Configurações',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF333333),
                    ),
                  ),
                ],
              ),
            ),
            // Conteúdo principal
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Seção CONTA - COMENTADA
                    // _buildSectionTitle('CONTA'),
                    // _buildMenuItem(
                    //   icon: Icons.person_outline,
                    //   title: 'Dados pessoais',
                    //   onTap: () {
                    //     // Implementar navegação para dados pessoais
                    //   },
                    // ),
                    // _buildMenuItem(
                    //   icon: Icons.key_outlined,
                    //   title: 'Informações de login',
                    //   onTap: () {
                    //     // Implementar navegação para informações de login
                    //   },
                    // ),

                    // const SizedBox(height: 0),

                    // Seção PREFERÊNCIAS
                    _buildSectionTitle('PREFERÊNCIAS'),
                    _buildMenuItem(
                      icon: Icons.notifications_outlined,
                      title: 'Notificações',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const NotificationSettingsPage(),
                          ),
                        );
                      },
                    ),
                    // _buildMenuItem(
                    //   icon: Icons.accessibility_outlined,
                    //   title: 'Acessibilidade',
                    //   onTap: () {
                    //     // Implementar navegação para acessibilidade
                    //   },
                    // ),
                    // _buildMenuItem(
                    //   icon: Icons.lock_outline,
                    //   title: 'Privacidade',
                    //   onTap: () {
                    //     // Implementar navegação para privacidade
                    //   },
                    // ),
                    _buildMenuItem(
                      icon: Icons.help_outline,
                      title: 'Suporte',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const SupportPage()),
                        );
                      },
                    ),
                    _buildMenuItem(
                      icon: Icons.logout,
                      title: 'Sair',
                      onTap: () {
                        _showLogoutDialog(context);
                      },
                      showArrow: false,
                      textColor: const Color(0xFFAA2222),
                      iconColor: const Color(0xFFAA2222),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, top: 24, bottom: 12, right: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: Color(0xFF666666),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool showArrow = true,
    Color? textColor,
    Color? iconColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 0),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        leading: Icon(
          icon,
          color: iconColor ?? const Color(0xFF333333),
          size: 22,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: textColor ?? const Color(0xFF333333),
          ),
        ),
        trailing: showArrow
            ? const Icon(
                Icons.chevron_right,
                color: Color(0xFF666666),
                size: 20,
              )
            : null,
        onTap: onTap,
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (dialogContext) {
        bool isLoading = false;
        return StatefulBuilder(
          builder: (context, setState) {
            return Stack(
              children: [
                BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                  child: GestureDetector(
                    onTap: isLoading ? null : () => Navigator.of(context).pop(),
                    child: Container(color: Colors.transparent),
                  ),
                ),
                Center(
                  child: Container(
                    width: MediaQuery.of(context).size.width * 0.6,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'ATENÇÃO',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Tem a certeza de que quer sair? Terá de fazer login novamente para usar o aplicativo.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w400,
                            fontSize: 15,
                            color: Color(0xFF888888),
                          ),
                        ),
                        const SizedBox(height: 28),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: isLoading
                                    ? null
                                    : () => Navigator.of(context).pop(),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                      color: Color(0xFF2176AE), width: 2),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                child: const Text(
                                  'Voltar',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                    color: Color(0xFF2176AE),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: isLoading
                                    ? null
                                    : () async {
                                        setState(() {
                                          isLoading = true;
                                        });
                                        await _handleLogout(context);
                                      },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2176AE),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  elevation: 0,
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor: AlwaysStoppedAnimation<Color>(
                                            Colors.white,
                                          ),
                                        ),
                                      )
                                    : const Text(
                                        'Sim',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w600,
                                          fontSize: 16,
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    try {
      debugPrint('═══════════════════════════════════════════');
      debugPrint('🚪 INICIANDO LOGOUT');
      debugPrint('═══════════════════════════════════════════');

      // Usar AuthService para fazer logout
      final authService = AuthService(http.Client());
      await authService.logout();

      debugPrint('✅ Logout realizado com sucesso!');
      debugPrint('🗑️ Dados da sessão limpos');
      debugPrint('═══════════════════════════════════════════');

      // Fechar o diálogo primeiro
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      // Navegar para a tela de login e remover todas as telas anteriores
      if (context.mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginPage()),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('❌ Erro ao fazer logout: $e');
      
      // Fechar o diálogo em caso de erro
      if (context.mounted) {
        Navigator.of(context).pop();
      }
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erro ao fazer logout. Tente novamente.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
