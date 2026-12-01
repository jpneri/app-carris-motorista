import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../notifications/notifications_page.dart';
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';

class MessagesPage extends StatefulWidget {
  final Function(int)? onNavigate;
  const MessagesPage({super.key, this.onNavigate});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  String _selectedFilter = 'Todos';

  final List<Map<String, dynamic>> _messages = [
    {
      'title': 'Resposta do Desafio',
      'category': 'De Supervisor para Equipe',
      'message': '18/11 • De Supervisor para Equipe',
      'type': 'recebida',
      'messageColor': Color(0xFF00B37E),
      'iconType': 'user',
      'date': '18/11',
      'isUnread': true,
    },
    {
      'title': 'João quer formar equipa consigo',
      'category': 'De João para Alexandre',
      'message': '18/11 • De João para Alexandre',
      'type': 'recebida',
      'messageColor': Color(0xFF00B37E),
      'iconType': 'user',
      'date': '18/11',
      'isUnread': true,
    },
    {
      'title': 'Fechamento do Trimestre',
      'category': 'De Supervisor para Equipe',
      'message': '18/11 • De Supervisor para Equipe',
      'type': 'recebida',
      'messageColor': Color(0xFF00B37E),
      'iconType': 'user',
      'date': '18/11',
      'isUnread': false,
    },
  ];

  List<Map<String, dynamic>> get filteredMessages {
    if (_selectedFilter == 'Todos') return _messages;
    return _messages.where((message) {
      if (_selectedFilter == 'Recebidas') return message['type'] == 'recebida';
      if (_selectedFilter == 'Sistema') return message['type'] == 'sistema';
      return true;
    }).toList();
  }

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
                    'Mensagens',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF333333),
                    ),
                  ),
                ],
              ),
            ),
            // Lista de mensagens
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(
                      color: const Color(0xFFEEEEEE),
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    children: filteredMessages.asMap().entries.map((entry) {
                      final index = entry.key;
                      final message = entry.value;
                      final isLast = index == filteredMessages.length - 1;

                      return GestureDetector(
                        onTap: () =>
                            _showMessageDetailBottomSheet(context, message),
                        child: _buildMessageItem(
                          message['title'],
                          message['category'],
                          message['message'],
                          message['messageColor'],
                          message['iconType'],
                          isLast: isLast,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterButton(String text, bool isSelected) {
    return Container(
      margin: const EdgeInsets.only(right: 10),
      child: TextButton(
        onPressed: () {
          setState(() {
            _selectedFilter = text;
          });
        },
        style: TextButton.styleFrom(
          backgroundColor: isSelected
              ? const Color.fromARGB(255, 222, 227, 230)
              : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: isSelected
                  ? const Color.fromARGB(255, 236, 236, 237)
                  : Colors.grey[300]!,
            ),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isSelected ? Colors.grey[800] : Colors.grey[600],
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildMessageItem(String title, String category, String message,
      Color messageColor, String iconType, // 'user' ou 'notification'
      {bool isLast = false}) {
    // Encontrar a mensagem correspondente para verificar se é não lida
    final messageData = _messages.firstWhere(
      (m) => m['title'] == title && m['category'] == category,
      orElse: () => {'isUnread': false},
    );
    final bool isUnread = messageData['isUnread'] ?? false;

    return Container(
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(
                  color: Color(0xFFEEEEEE),
                  width: 1,
                ),
              ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      child: Row(
        children: [
          // Título e categoria
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    color: Color(0xFF666666),
                  ),
                ),
              ],
            ),
          ),
          // Indicador de mensagem não lida
          if (isUnread)
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Color(0xFFE1261C),
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }

  void _showMessageDetailBottomSheet(
      BuildContext context, Map<String, dynamic> message) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.65,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          children: [
            // Handle do bottom sheet
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Conteúdo da mensagem
            Expanded(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Remetente e data
                    Text(
                      'De: João Pedro (18/11/2024 • 9:27 AM)',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Assunto
                    Text(
                      'Assunto: ${message['title']}',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Separador
                    Container(
                      height: 1,
                      color: const Color(0xFFEEEEEE),
                    ),
                    const SizedBox(height: 16),
                    // Corpo da mensagem
                    const Text(
                      'Duis aute irure dolor in reprehenderit in voluptate velit esse cillum dolore eu fugiat nulla pariatur. Excepteur sint occaecat cupidatat non proident.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        color: Color(0xFF666666),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Seção de pontos - apenas para "Resposta do Desafio"
                    if (message['title'] == 'Resposta do Desafio') ...[
                      const Text(
                        'Pontos',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF333333),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Ponto B
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F4F4),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Center(
                              child: Image.asset(
                                'assets/images/diamante.png',
                                width: 24,
                                height: 24,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                '+450',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF333333),
                                ),
                              ),
                              Text(
                                'Ponto B',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  color: Color(0xFF666666),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Ponto A
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFE395),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Center(
                              child: Image.asset(
                                'assets/images/estela.png',
                                width: 24,
                                height: 24,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                '+580',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF333333),
                                ),
                              ),
                              Text(
                                'Ponto A',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  color: Color(0xFF666666),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
                  ],
                ),
              ),
            ),
            // Botão inferior - apenas para "Resposta do Desafio"
            if (message['title'] == 'Resposta do Desafio')
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onNavigate
                          ?.call(5); // Navega para a página de pontos
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Meus pontos',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
