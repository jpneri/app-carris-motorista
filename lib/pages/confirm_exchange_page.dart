import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'exchange_success_page.dart';
import '../services/preferences_service.dart';
import '../api/recompensa_service.dart';
import '../api/auth_service.dart';
import 'package:http/http.dart' as http;
import 'dart:developer' as developer;

class ConfirmExchangePage extends StatefulWidget {
  final Map<String, dynamic> product;
  final int currentBalance;
  final Function(int)? onNavigate;

  const ConfirmExchangePage({
    super.key,
    required this.product,
    required this.currentBalance,
    this.onNavigate,
  });

  @override
  State<ConfirmExchangePage> createState() => _ConfirmExchangePageState();
}

class _ConfirmExchangePageState extends State<ConfirmExchangePage> {
  int currentBalance = 0;
  int balanceAfterExchange = 0;
  bool _isLoading = true;
  bool _isConfirming = false;
  String _tipoMoeda = 'ouro'; // ouro ou prata

  @override
  void initState() {
    super.initState();
    _loadUserBalance();
  }

  Future<void> _loadUserBalance() async {
    try {
      final preferencesService = PreferencesService();
      await preferencesService.init();
      final userInfo = await preferencesService.getUserInfo();
      
      if (userInfo != null) {
        // Determina qual tipo de moeda o produto usa
        final pontos = widget.product['points'] as Map<String, dynamic>?;
        final tipoMoeda = pontos?['type']?.toString().toLowerCase() ?? 'ouro';
        
        // Busca o saldo da moeda correspondente
        int saldo = 0;
        if (tipoMoeda == 'prata') {
          // prata = diamante no sistema
          saldo = userInfo['diamante'] ?? 0;
          _tipoMoeda = 'prata';
        } else {
          // ouro = ouro no sistema
          saldo = userInfo['ouro'] ?? 0;
          _tipoMoeda = 'ouro';
        }
        
        final valorProduto = int.tryParse(widget.product['points']['value'].toString()) ?? 0;
        
        setState(() {
          currentBalance = saldo;
          balanceAfterExchange = saldo - valorProduto;
          _isLoading = false;
        });
        
        debugPrint('💰 Tipo moeda: $tipoMoeda');
        debugPrint('💰 Saldo atual: $saldo');
        debugPrint('💰 Valor produto: $valorProduto');
        debugPrint('💰 Saldo após troca: ${saldo - valorProduto}');
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Erro ao carregar saldo: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Configura a cor dos ícones do sistema
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Botão Voltar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () {
                      FocusScope.of(context)
                          .unfocus(); // Remove o foco de qualquer campo
                      Navigator.pop(context); // Fecha a página atual
                      Navigator.pop(context); // Fecha o bottom sheet
                    },
                    child: Row(
                      children: [
                        const Icon(
                          Icons.chevron_left,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Voltar',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Botão fechar
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 160),

              // Título e descrição
              const Text(
                'Está quase!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 16),

              Text(
                'Ao prosseguir, as moedas serão debitadas da sua conta e a troca seguirá para confirmação. Confere tudo com atenção e caso esteja tudo certo clica em Confirmar para finalizar.',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 48),

              // Texto de confirmação
              Text.rich(
                TextSpan(
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                  children: [
                    const TextSpan(text: 'Deseja trocar '),
                    TextSpan(
                      text: '${widget.product['points']['value']} ',
                    ),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Image.asset(
                        _tipoMoeda == 'ouro' 
                            ? 'assets/images/estela.png' 
                            : 'assets/images/diamante.png',
                        width: 28,
                        height: 28,
                      ),
                    ),
                    const TextSpan(text: ' por\n'),
                    TextSpan(text: '${widget.product['title']}'),
                    const TextSpan(text: '?'),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Saldo atual e após troca
              if (_isLoading)
                const Center(
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              else ...[
                Row(
                  children: [
                    Text(
                      'Saldo atual: ',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 14,
                      ),
                    ),
                    Image.asset(
                      _tipoMoeda == 'ouro' 
                          ? 'assets/images/estela.png' 
                          : 'assets/images/diamante.png',
                      width: 16,
                      height: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      currentBalance.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      'Saldo após a troca: ',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 14,
                      ),
                    ),
                    Image.asset(
                      _tipoMoeda == 'ouro' 
                          ? 'assets/images/estela.png' 
                          : 'assets/images/diamante.png',
                      width: 16,
                      height: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      balanceAfterExchange.toString(),
                      style: TextStyle(
                        color: balanceAfterExchange >= 0 
                            ? Colors.white 
                            : Colors.red,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (balanceAfterExchange < 0)
                      Text(
                        ' (saldo insuficiente)',
                        style: TextStyle(
                          color: Colors.red.withOpacity(0.8),
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ],

              const Spacer(),

              // Botão confirmar
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: (_isLoading || balanceAfterExchange < 0 || _isConfirming) 
                      ? null 
                      : () async {
                    developer.log('Iniciando processo de confirmação da troca');
                    developer.log('Dados do produto: ${widget.product}');

                    setState(() {
                      _isConfirming = true;
                    });

                    try {
                      // Obtém ID da recompensa
                      final recompensaId = int.tryParse(widget.product['id'].toString());
                      if (recompensaId == null) {
                        throw Exception('ID da recompensa inválido');
                      }

                      // Obtém valor e moeda
                      final valor = double.tryParse(widget.product['points']['value'].toString()) ?? 0.0;
                      if (valor <= 0) {
                        throw Exception('Valor da troca inválido');
                      }

                      // Cria serviço de recompensa
                      final authService = AuthService(http.Client());
                      final recompensaService = RecompensaService(http.Client(), authService);

                      // Chama API para criar troca
                      developer.log('Chamando API para criar troca...');
                      final resultado = await recompensaService.criarTroca(
                        recompensaId: recompensaId,
                        valor: valor,
                        moeda: _tipoMoeda,
                      );

                      if (!mounted) return;

                      // Verifica se houve erro
                      if (resultado == null || resultado.containsKey('error')) {
                        final mensagemErro = resultado?['error'] ?? 'Erro ao criar troca';
                        developer.log('Erro ao criar troca: $mensagemErro');
                        
                        setState(() {
                          _isConfirming = false;
                        });

                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(mensagemErro),
                            backgroundColor: Colors.red,
                            duration: const Duration(seconds: 4),
                          ),
                        );
                        return;
                      }

                      developer.log('✅ Troca criada com sucesso: $resultado');

                      // Atualiza dados do usuário (saldo) após troca bem-sucedida
                      developer.log('Atualizando dados do usuário...');
                      await authService.refreshUserData();
                      developer.log('✅ Dados do usuário atualizados');

                      if (!mounted) return;

                      setState(() {
                        _isConfirming = false;
                      });

                      // Navega para a página de sucesso
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ExchangeSuccessPage(
                            product: widget.product,
                            onNavigate: widget.onNavigate,
                          ),
                        ),
                      );
                    } catch (e) {
                      developer.log('❌ Erro ao confirmar a troca: $e');
                      if (!mounted) return;

                      setState(() {
                        _isConfirming = false;
                      });

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Erro ao confirmar a troca: ${e.toString()}'),
                          backgroundColor: Colors.red,
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD700),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: _isConfirming
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.black,
                          ),
                        )
                      : const Text(
                          'Confirmar',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 16),

              // Link para voltar
              Center(
                child: GestureDetector(
                  onTap: () {
                    FocusScope.of(context)
                        .unfocus(); // Remove o foco de qualquer campo
                    Navigator.pop(context); // Fecha a página atual
                    Navigator.pop(context); // Fecha o bottom sheet
                  },
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 12,
                      ),
                      children: [
                        const TextSpan(text: 'Voltar para '),
                        TextSpan(
                          text: 'Página da Recompensa',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
