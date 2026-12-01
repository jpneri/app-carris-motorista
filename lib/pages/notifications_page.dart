import 'package:flutter/material.dart';

class NotificationsPage extends StatelessWidget {
  final Function(int)? onNavigate;
  const NotificationsPage({super.key, this.onNavigate});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Notificações',
          style: TextStyle(
            color: Color(0xFF333333),
            fontSize: 18,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () {
            if (onNavigate != null) {
              onNavigate!(4);
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      body: const Center(
        child: Text('Página de Notificações em Desenvolvimento'),
      ),
    );
  }
}
