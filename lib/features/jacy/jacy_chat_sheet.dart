import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ykera_widgets.dart'; // Para usar a JacyAvatar
import 'jacy_repository.dart';

class JacyChatSheet extends StatefulWidget {
  const JacyChatSheet({super.key});

  @override
  State<JacyChatSheet> createState() => _JacyChatSheetState();
}

class _JacyChatSheetState extends State<JacyChatSheet> {
  final _repo = JacyRepository();
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  
  // Histórico local da conversa: 'role' pode ser 'user' ou 'jacy'
  final List<Map<String, String>> _mensagens = [
    {'role': 'jacy', 'texto': 'Olá! Sou a Jacy. Como posso ajudar-te hoje?'}
  ];
  
  bool _pensando = false;

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _rolarParaBaixo() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _enviar() async {
    final texto = _controller.text.trim();
    if (texto.isEmpty) return;

    setState(() {
      _mensagens.add({'role': 'user', 'texto': texto});
      _pensando = true;
    });
    _controller.clear();
    _rolarParaBaixo();

    final resposta = await _repo.falarComJacy(texto);

    if (mounted) {
      setState(() {
        _mensagens.add({'role': 'jacy', 'texto': resposta});
        _pensando = false;
      });
      _rolarParaBaixo();
    }
  }

  @override
  Widget build(BuildContext context) {
    // viewInsets.bottom garante que a janela sobe quando o teclado aparece
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    
    return Container(
      height: MediaQuery.of(context).size.height * 0.75, // Ocupa 75% do ecrã
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Cabeçalho
          Row(
            children: [
              const JacyAvatar(size: 40),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Jacy', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    Text('Assistente Virtual Ykera', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const Divider(),
          
          // Histórico de Mensagens
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              itemCount: _mensagens.length,
              itemBuilder: (context, i) {
                final msg = _mensagens[i];
                final isUser = msg['role'] == 'user';
                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isUser ? Colors.white : AppColors.purple.withValues(alpha: 0.1),
                      gradient: isUser ? AppGradients.candy : null,
                      borderRadius: BorderRadius.circular(16),
                      border: isUser ? null : Border.all(color: AppColors.purple.withValues(alpha: 0.2)),
                    ),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.75,
                    ),
                    child: Text(
                      msg['texto']!,
                      style: TextStyle(color: isUser ? Colors.white : AppColors.ink),
                    ),
                  ),
                );
              },
            ),
          ),
          
          // Indicador de "a escrever"
          if (_pensando)
            const Padding(
              padding: EdgeInsets.only(bottom: 8.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('A Jacy está a pensar...', style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic, fontSize: 12)),
              ),
            ),
            
          // Campo de Texto e Botão
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  onSubmitted: (_) => _enviar(),
                  decoration: InputDecoration(
                    hintText: 'Pergunta algo à Jacy...',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppGradients.candy,
                ),
                child: IconButton(
                  icon: const Icon(Icons.send, color: Colors.white),
                  onPressed: _pensando ? null : _enviar,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}