import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../notifications/notifications_page.dart';
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';

class MyPointsPage extends StatelessWidget {
  final Function(int)? onNavigate;
  const MyPointsPage({super.key, this.onNavigate});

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
                        onNavigate?.call(4);
                      },
                      child: const CircleAvatar(
                        radius: 20,
                        backgroundColor: Color(0xFFFFC27D),
                        child: Icon(Icons.person, color: Color(0xFFA62100)),
                      ),
                    ),
                    Row(
                      children: const [
                        UserPointsDisplay(
                          textColor: Color(0xFF333333),
                        ),
                      ],
                    ),
                    NotificationIcon(onNavigate: (index) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const NotificationsPage(),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            // Container com nome e pontos

            // Título da página
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
              color: const Color(0xFFF4F4F4),
              child: SizedBox(
                height: 5,
              ),
            ),

            // Conteúdo principal
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: const [],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  BottomNavigationBarItem _buildNavItem(String imagePath, String label) {
    return BottomNavigationBarItem(
      icon: Image.asset(
        imagePath,
        width: 24,
        height: 24,
        color: const Color(0xFF666666),
      ),
      label: label,
    );
  }
}
