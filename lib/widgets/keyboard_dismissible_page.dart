import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KeyboardDismissiblePage extends StatelessWidget {
  final Widget child;

  const KeyboardDismissiblePage({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (MediaQuery.of(context).viewInsets.bottom > 0) {
          // Se o teclado estiver visível, fecha ele
          SystemChannels.textInput.invokeMethod('TextInput.hide');
          return false; // Não fecha a página ainda
        }
        return true; // Fecha a página normalmente
      },
      child: GestureDetector(
        onTap: () {
          // Fecha o teclado ao tocar fora dos campos de texto
          FocusScope.of(context).unfocus();
        },
        child: child,
      ),
    );
  }
}
