import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../notifications/notifications_page.dart';
import 'home.dart';
import '../store/store_page.dart';
import '../interactions/interactions_page.dart';
import '../courses/courses_page.dart';
import '../profile/profile_page.dart';
import '../points/points_page.dart';
import '../pages/my_interactions_page.dart';
import '../pages/group_members_page.dart';
import '../pages/my_teams_page.dart';
import '../pages/my_exchanges_page.dart';
import '../pages/support_page.dart';
import '../pages/sugestao_integracao_page.dart';
import '../pages/my_courses_page.dart';
import '../pages/SettingsPage.dart';
import '../pages/messages_page.dart';
import '../api/auth_service.dart';
import '../services/auth_state_service.dart';
import '../services/preferences_service.dart';
import '../login/login_page.dart';
import '../services/campos_app_link_service.dart';
import '../services/push_notification_service.dart';
import '../services/shell_tab_navigation.dart';

class MainNavigation extends StatefulWidget {
  final int? initialIndex;
  const MainNavigation({super.key, this.initialIndex});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    // Define o índice inicial se fornecido
    if (widget.initialIndex != null) {
      _selectedIndex = widget.initialIndex!;
    }
    _pages = [
      InicioPagina(onNavigate: _onItemTapped),
      LojaPagina(onNavigate: _onItemTapped),
      InteracoesPagina(onNavigate: _onItemTapped),
      CursosPagina(onNavigate: _onItemTapped),
      ProfilePage(onNavigate: _onItemTapped),
      PontosPagina(onNavigate: _onItemTapped),
      MyInteractionsPage(onNavigate: _onItemTapped),
      MyTeamsPage(onNavigate: _onItemTapped),
      SugestaoIntegracaoPage(onNavigate: _onItemTapped),
      MyExchangesPage(onNavigate: _onItemTapped),
      SupportPage(onNavigate: _onItemTapped),
      SettingsPage(onNavigate: _onItemTapped),
      NotificationsPage(onNavigate: _onItemTapped),
      MyCoursesPage(onNavigate: _onItemTapped),
      MessagesPage(onNavigate: _onItemTapped),
      GroupMembersPage(onNavigate: _onItemTapped),
    ];

    // Escuta quando logout é necessário (token inválido/expirado)
    AuthStateService.addLogoutListener(_handleLogoutRequired);

    // Atualiza informações do dispositivo quando o app é aberto
    _updateDeviceInBackground();

    mainShellSwitchTab = _onItemTapped;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await PushNotificationService.consumePendingNavigationIfLoggedIn();
      await CamposAppLinkService.consumePendingIfLoggedIn();
    });
  }

  @override
  void dispose() {
    AuthStateService.removeLogoutListener(_handleLogoutRequired);
    mainShellSwitchTab = null;
    super.dispose();
  }

  void _handleLogoutRequired() {
    debugPrint('🚨 Logout necessário detectado! Redirecionando para login...');
    // Navega para a tela de login removendo todas as telas anteriores
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginPage()),
        (route) => false,
      );
    }
  }

  void _updateDeviceInBackground() async {
    // Executa em background sem bloquear a UI
    // Aguarda mais tempo para garantir que o SharedPreferences esteja totalmente carregado
    await Future.delayed(const Duration(milliseconds: 800));

    // Verifica se o usuário está logado antes de tentar atualizar o dispositivo
    final preferencesService = PreferencesService();
    await preferencesService.init();
    final isLoggedIn = await preferencesService.getIsLoggedIn();

    if (!isLoggedIn) {
      debugPrint(
          '🔐 Usuário não está logado. Pulando atualização do dispositivo.');
      return;
    }

    debugPrint(
        '🔐 Usuário está logado. Atualizando informações do dispositivo...');
    final authService = AuthService(http.Client());
    await authService.updateDevice();
  }

  void _onItemTapped(int index) {
    print('Navegando para o índice: $index'); // Debug

    // Atualiza dados do usuário e recarrega Home quando clicar no Home (índice 0)
    if (index == 0) {
      _refreshUserDataInBackground();
      debugPrint('🔄 Forçando refresh da página Home...');
      InicioPagina.refresh();
    }

    // Atualiza dados do usuário quando clicar no Profile (índice 4)
    if (index == 4) {
      _refreshUserDataInBackground();
    }

    // Recarrega transações quando navegar para Meus Pontos (índice 5)
    if (index == 5) {
      debugPrint('🔄 Forçando refresh da página de pontos...');
      PontosPagina.refresh();
    }

    // Recarrega cursos quando navegar para Meus Cursos (índice 13)
    if (index == 13) {
      debugPrint('🔄 Forçando refresh da página de meus cursos...');
      MyCoursesPage.refresh();
    }

    // Recarrega cursos quando navegar para Cursos (índice 3)
    if (index == 3) {
      debugPrint('🔄 Forçando refresh da página de cursos...');
      CursosPagina.refresh();
    }

    // Recarrega loja quando navegar para Loja (índice 1)
    if (index == 1) {
      debugPrint('🔄 Forçando refresh da página de loja...');
      LojaPagina.refresh();
    }

    // Recarrega interações quando navegar para Interações (índice 2)
    if (index == 2) {
      debugPrint('🔄 Forçando refresh da página de interações...');
      InteracoesPagina.refresh();
    }

    // Recarrega notificações quando navegar para Notificações (índice 12)
    if (index == 12) {
      debugPrint('🔄 Forçando refresh da página de notificações...');
      NotificationsPage.refresh();
    }

    // Recarrega trocas quando navegar para Minhas Trocas (índice 9)
    if (index == 9) {
      debugPrint('🔄 Forçando refresh da página de minhas trocas...');
      MyExchangesPage.refresh();
    }

    // Recarrega grupos quando navegar para Minhas Equipas (índice 7)
    if (index == 7) {
      debugPrint('🔄 Forçando refresh da página de minhas equipas...');
      MyTeamsPage.refresh();
    }

    if (index >= 0 && index < _pages.length) {
      setState(() {
        _selectedIndex = index;
      });
    }
  }

  void _refreshUserDataInBackground() async {
    // Verifica se o usuário está logado antes de tentar atualizar dados
    final preferencesService = PreferencesService();
    await preferencesService.init();
    final isLoggedIn = await preferencesService.getIsLoggedIn();

    if (!isLoggedIn) {
      debugPrint(
          '🔐 Usuário não está logado. Pulando atualização de dados do usuário.');
      return;
    }

    // Executa em background sem bloquear a UI
    Future.microtask(() async {
      final authService = AuthService(http.Client());
      await authService.refreshUserData();
    });
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );

    final int bottomNavIndex = _selectedIndex.clamp(0, 3);

    return Scaffold(
      backgroundColor: Colors.white,
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      bottomNavigationBar: BottomNavigationBar(
        items: [
          _buildNavItem('assets/images/menu_home.png', 'Home', 0),
          _buildNavItem('assets/images/menu_loja.png', 'Loja', 1),
          _buildNavItem('assets/images/menu_interacoes.png', 'Interações', 2),
          _buildNavItem('assets/images/menu_cursos.png', 'Cursos', 3),
        ],
        currentIndex: bottomNavIndex,
        selectedItemColor: Colors.black,
        unselectedItemColor: const Color(0xFF666666),
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          if (index >= 0 && index <= 3) {
            _onItemTapped(index);
          }
        },
        backgroundColor: Colors.white,
        showUnselectedLabels: true,
        selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w600, fontSize: 12, color: Colors.black),
        unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 12,
            color: Color(0xFF666666)),
        elevation: 8.0,
      ),
    );
  }

  BottomNavigationBarItem _buildNavItem(
      String imagePath, String label, int index) {
    return BottomNavigationBarItem(
      icon: Image.asset(
        imagePath,
        width: 24,
        height: 24,
        color: _selectedIndex == index ? Colors.black : const Color(0xFF666666),
      ),
      label: label,
    );
  }
}
