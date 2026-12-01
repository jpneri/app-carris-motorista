import 'package:flutter/material.dart';

class OutraPagina extends StatefulWidget {
  const OutraPagina({super.key});

  @override
  State<OutraPagina> createState() => _OutraPaginaState();
}

class _OutraPaginaState extends State<OutraPagina> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Outra Página'),
      ),
      body: Center(
        child: const Text('Conteúdo da Outra Página'),
      ),
    );
  }
}
