import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/user_points_display.dart';
import '../widgets/notification_icon.dart';
import '../widgets/user_greeting.dart';

class MyInteractionsPage extends StatelessWidget {
  final Function(int)? onNavigate;
  const MyInteractionsPage({super.key, this.onNavigate});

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
                    Image.asset(
                      'assets/images/logo_splash.png',
                      width: 100,
                    ),
                    NotificationIcon(onNavigate: onNavigate),
                  ],
                ),
              ),
            ),

            // Container com nome e pontos
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
              color: const Color(0xFFF4F4F4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const UserGreeting(),
                  // ignore: prefer_const_constructors
                  const UserPointsDisplay(
                    textColor: Color(0xFF333333),
                  ),
                ],
              ),
            ),
            // Título da página
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
              color: const Color(0xFFF4F4F4),
              child: const SizedBox(
                height: 5,
              ),
            ),
            // Conteúdo principal
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Topo com seta, título e filtro
                    Row(
                      children: [
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: () {
                              onNavigate?.call(4);
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(6.0),
                              child: Icon(Icons.arrow_back_ios_new,
                                  color: Colors.black, size: 22),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Minhas Interações',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF333333),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.tune,
                              color: Color(0xFF222222), size: 24),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                fullscreenDialog: true,
                                builder: (context) =>
                                    const InteractionsFilterPage(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(
                          horizontal: 0, vertical: 0),
                      padding: const EdgeInsets.symmetric(
                          vertical: 0, horizontal: 0),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.10),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        // border removida
                      ),
                      child: Column(
                        children: [
                          _InteractionCard(
                            title: 'Comunicação Pessoal',
                            subtitle: 'Quiz',
                            status: 'Aguardando',
                            statusColor: Colors.red,
                            statusDescription: 'Você ainda não enviou',
                            statusType: _InteractionStatusType.waiting,
                            onNavigate: onNavigate,
                          ),
                          const Divider(
                            height: 1,
                            thickness: 1,
                            color: Color(0xFFE5E5E5),
                          ),
                          _InteractionCard(
                            title: 'Sugestões de Integração',
                            subtitle: 'Desafio',
                            status: 'Enviado',
                            statusColor: Colors.blue,
                            statusDescription:
                                'Aguarde um administrador aprovar...',
                            statusType: _InteractionStatusType.sent,
                            onNavigate: onNavigate,
                          ),
                          const Divider(
                            height: 1,
                            thickness: 1,
                            color: Color(0xFFE5E5E5),
                          ),
                          _InteractionCard(
                            title: 'Fechamento do Trimestre',
                            subtitle: 'Feedback',
                            status: '',
                            statusColor: Colors.green,
                            statusDescription: '',
                            statusType: _InteractionStatusType.done,
                            onNavigate: onNavigate,
                          ),
                        ],
                      ),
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
}

enum _InteractionStatusType { waiting, sent, done }

class _InteractionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String status;
  final Color statusColor;
  final String statusDescription;
  final _InteractionStatusType statusType;
  final Function(int)? onNavigate;

  const _InteractionCard({
    required this.title,
    required this.subtitle,
    required this.status,
    required this.statusColor,
    required this.statusDescription,
    required this.statusType,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => _InteractionDetailSheet(
            title: title,
            subtitle: subtitle,
            status: status,
            statusType: statusType,
            onNavigate: onNavigate,
          ),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        decoration: const BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.zero,
          border: null,
          boxShadow: [],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF222222),
                            height: 1.1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (statusType == _InteractionStatusType.done)
                        Padding(
                          padding: const EdgeInsets.only(left: 6, top: 2),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: Color(0xFF4CAF50),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.check,
                                color: Colors.white, size: 18),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(left: 6, top: 2),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          subtitle,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            color: Color(0xFFB0B0B0),
                            height: 1.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (statusDescription.isNotEmpty)
                        Expanded(
                          flex: 3,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Text(
                              statusDescription,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: Color(0xFFB0B0B0),
                                height: 1.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Bottom sheet detalhado igual ao print
class _InteractionDetailSheet extends StatelessWidget {
  final String title;
  final String subtitle;
  final String status;
  final _InteractionStatusType statusType;
  final Function(int)? onNavigate;

  const _InteractionDetailSheet({
    required this.title,
    required this.subtitle,
    required this.status,
    required this.statusType,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    // Dados de exemplo para cada status
    final isWaiting = statusType == _InteractionStatusType.waiting;
    final isSent = statusType == _InteractionStatusType.sent;
    final isDone = statusType == _InteractionStatusType.done;
    final String badgeLabel = isWaiting
        ? 'QUIZ'
        : isSent
            ? 'DESAFIO EM EQUIPE'
            : 'FEEDBACK';
    final Color badgeColor = isWaiting
        ? const Color(0xFFD32F2F)
        : isSent
            ? const Color(0xFF1976D2)
            : const Color(0xFF43A047);
    final String date = '6/nov/2024';
    final String instructions =
        'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor.';
    final String description =
        'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor.';
    final int points = 90;
    final List<String> avatars = [
      'assets/images/avatar.png',
      'assets/images/avatar.png',
      'assets/images/avatar.png',
    ]; // Exemplo

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 5,
                  margin: const EdgeInsets.only(top: 8, bottom: 18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0E0E0),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Stack(
                children: [
                  Container(
                    width: double.infinity,
                    height: 110,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F7F7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Center(
                      child: Icon(Icons.person,
                          size: 36, color: Color(0xFFCCCCCC)),
                    ),
                  ),
                  Positioned(
                    top: 16,
                    right: 16,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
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
                                width: 20,
                                height: 20,
                              ),
                              const SizedBox(width: 4),
                              Text('$points',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isWaiting
                                  ? const Color(0xFFD32F2F)
                                  : isSent
                                      ? const Color(0xFF1976D2)
                                      : const Color(0xFF43A047),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close,
                                color: Colors.white, size: 20),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      badgeLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
                  if (isSent)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Row(
                        children: avatars
                            .asMap()
                            .entries
                            .map((entry) => Transform.translate(
                                  offset: Offset(-8.0 * entry.key, 0),
                                  child: CircleAvatar(
                                    radius: 13,
                                    backgroundImage: AssetImage(entry.value),
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                isDone ? 'Feedback Trimestral' : title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.black,
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Iniciado em $date',
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF888888),
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(height: 18),
              _StatusStepper(statusType: statusType),
              const SizedBox(height: 20),
              Text(
                isDone ? 'Descrição' : 'Instruções',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.black,
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isDone ? description : instructions,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF888888),
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: isWaiting
                    ? ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          Future.delayed(const Duration(milliseconds: 200), () {
                            if (onNavigate != null) onNavigate!(3);
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Retomar',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Inter',
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }
}

// Stepper ajustado: linha passa pelo centro das bolinhas, texto abaixo
class _StatusStepper extends StatelessWidget {
  final _InteractionStatusType statusType;
  const _StatusStepper({required this.statusType});

  @override
  Widget build(BuildContext context) {
    final activeColor = statusType == _InteractionStatusType.waiting
        ? const Color(0xFFD32F2F)
        : statusType == _InteractionStatusType.sent
            ? const Color(0xFF1976D2)
            : const Color(0xFF43A047);
    final currentStep = statusType == _InteractionStatusType.waiting
        ? 0
        : statusType == _InteractionStatusType.sent
            ? 1
            : 2;
    final steps = ['Aguardando', 'Enviado', 'Concluído'];
    const double circleSize = 20; // Bolinhas um pouco maiores
    const double lineHeight = 2; // Linha um pouco mais grossa
    return Column(
      children: [
        Center(
          child: SizedBox(
            width: 400, // Área mais larga
            height: circleSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Linha horizontal
                Positioned(
                  left: circleSize + 20, // Começa após a primeira bolinha
                  right: circleSize + 20, // Termina antes da última bolinha
                  top: (circleSize - lineHeight) / 2,
                  child: Container(
                    height: lineHeight,
                    color: const Color(0xFFCCCCCC),
                  ),
                ),
                // Bolinhas
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(3, (i) {
                    final isActive = i == currentStep;
                    return Container(
                      width: 100, // Espaçamento maior entre itens
                      alignment: Alignment.center,
                      height: circleSize,
                      child: Container(
                        width: circleSize,
                        height: circleSize,
                        decoration: BoxDecoration(
                          color: isActive ? activeColor : Colors.white,
                          border: Border.all(
                            color: isActive
                                ? activeColor
                                : const Color(0xFFCCCCCC),
                            width: 2,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: isActive
                            ? const Icon(Icons.check,
                                color: Colors.white, size: 12) // Ícone menor
                            : null,
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6), // Menos espaço entre círculos e texto
        Center(
          child: SizedBox(
            width: 400, // Área mais larga
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(3, (i) {
                final isActive = i == currentStep;
                return SizedBox(
                  width: 100, // Espaçamento maior entre itens
                  child: Align(
                    alignment: Alignment.center,
                    child: Text(
                      steps[i],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12, // Texto um pouco maior
                        color: isActive ? activeColor : const Color(0xFF888888),
                        fontWeight:
                            isActive ? FontWeight.w700 : FontWeight.w400,
                        fontFamily: 'Inter',
                        overflow: TextOverflow.ellipsis,
                      ),
                      softWrap: false,
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }
}

// Nova página de filtro em sobreposição independente
class InteractionsFilterPage extends StatefulWidget {
  const InteractionsFilterPage({Key? key}) : super(key: key);

  @override
  State<InteractionsFilterPage> createState() => _InteractionsFilterPageState();
}

class _InteractionsFilterPageState extends State<InteractionsFilterPage> {
  final List<String> types = ['todas', 'quiz', 'feedback', 'desafios'];
  final List<String> statuses = ['todos', 'aguardando', 'enviado', 'concluído'];
  String selectedType = 'todas';
  String selectedStatus = 'todos';

  bool get isDefault => selectedType == 'todas' && selectedStatus == 'todos';

  void _selectType(String type) {
    setState(() {
      selectedType = type;
    });
  }

  void _selectStatus(String status) {
    setState(() {
      selectedStatus = status;
    });
  }

  void _closeAndReturn() {
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  const Text(
                    'Filtrar por',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'tipo',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final type in types) ...[
                          _FilterChip(
                            label: type,
                            selected: selectedType == type,
                            onTap: () => _selectType(type),
                          ),
                          if (type != types.last) const SizedBox(width: 8),
                        ]
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'status',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final status in statuses) ...[
                          _FilterChip(
                            label: status,
                            selected: selectedStatus == status,
                            onTap: () => _selectStatus(status),
                          ),
                          if (status != statuses.last) const SizedBox(width: 8),
                        ]
                      ],
                    ),
                  ),
                  const SizedBox(height: 36),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _closeAndReturn,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                                color: Colors.black, width: 1.2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: const Text(
                            'cancelar',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isDefault ? null : _closeAndReturn,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDefault
                                ? const Color(0xFFD9D9D9)
                                : Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: Text(
                            'filtrar',
                            style: TextStyle(
                              color: isDefault ? Colors.black : Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: GestureDetector(
                onTap: _closeAndReturn,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(6),
                  child: const Icon(Icons.close, color: Colors.white, size: 22),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  const _FilterChip({required this.label, this.selected = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFE100) : Colors.white,
          border: Border.all(
            color: selected ? const Color(0xFFFFE100) : const Color(0xFFDDDDDD),
            width: 1.2,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.black : Colors.black87,
            fontWeight: FontWeight.w500,
            fontSize: 15,
            fontFamily: 'Inter',
          ),
        ),
      ),
    );
  }
}

// Modal de filtro igual ao print (mantido para compatibilidade)
class _FilterModal extends StatefulWidget {
  const _FilterModal();

  @override
  State<_FilterModal> createState() => _FilterModalState();
}

class _FilterModalState extends State<_FilterModal> {
  int selectedType = 0;
  int selectedStatus = 0;

  final List<String> types = ['todas', 'quiz', 'feedback', 'desafios'];
  final List<String> statuses = ['todos', 'aguardando', 'enviado', 'concluído'];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Filtrar por',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'tipo',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w400,
              fontSize: 15,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(
                types.length,
                (i) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          types[i],
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
                            fontSize: 15,
                            color: i == selectedType
                                ? Colors.black
                                : const Color(0xFF222222),
                          ),
                        ),
                        selected: selectedType == i,
                        selectedColor: const Color(0xFFFFEB3B),
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(
                              color: i == selectedType
                                  ? const Color(0xFFFFEB3B)
                                  : const Color(0xFFBDBDBD)),
                        ),
                        onSelected: (_) => setState(() => selectedType = i),
                        labelPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 2),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    )),
          ),
          const SizedBox(height: 22),
          const Text(
            'status',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w400,
              fontSize: 15,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(
                statuses.length,
                (i) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          statuses[i],
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
                            fontSize: 15,
                            color: i == selectedStatus
                                ? Colors.black
                                : const Color(0xFF222222),
                          ),
                        ),
                        selected: selectedStatus == i,
                        selectedColor: const Color(0xFFFFEB3B),
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(
                              color: i == selectedStatus
                                  ? const Color(0xFFFFEB3B)
                                  : const Color(0xFFBDBDBD)),
                        ),
                        onSelected: (_) => setState(() => selectedStatus = i),
                        labelPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 2),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    )),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    side:
                        const BorderSide(color: Color(0xFF222222), width: 1.2),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    'cancelar',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                      color: Color(0xFF222222),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD9D9D9),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 0,
                  ),
                  child: const Text(
                    'filtrar',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                      color: Color(0xFF222222),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
