import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ykera_widgets.dart';
import '../auth/auth_repository.dart' show Papel;
import '../auth/welcome_screen.dart' show WelcomeScreen, ykeraRoute;
import '../chat/chat_repository.dart';
import '../chat/chat_screen.dart';
import '../fancafe/fancafe_screen.dart';
import '../jacy/jacy_chat_sheet.dart'; // <-- Importação da Jacy

/// Início: conversas existentes e, para a veterana, sugestões de mentoria.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _Dados {
  _Dados(this.papel, this.conversas, this.sugestoes);
  final Papel papel;
  final List<ConversaResumo> conversas;
  final List<SugestaoMatch> sugestoes;
}

class _HomeScreenState extends State<HomeScreen> {
  final _repo = ChatRepository();
  late Future<_Dados> _futuro = _carregar();

  Future<_Dados> _carregar() async {
    final papel = await _repo.meuPapel();
    final conversas = await _repo.conversas();
    final sugestoes = papel == Papel.veterana
        ? await _repo.sugestoes(await _repo.calourasEmConversa())
        : <SugestaoMatch>[];
    return _Dados(papel, conversas, sugestoes);
  }

  void _recarregar() {
    setState(() {
      _futuro = _carregar();
    });
  }

  Future<void> _abrir(Papel papel, String id, String titulo) async {
    await Navigator.push(
      context,
      ykeraRoute(
          ChatScreen(conversaId: id, meuPapel: papel, titulo: titulo)),
    );
    if (mounted) _recarregar();
  }

  Future<void> _iniciar(Papel papel, SugestaoMatch s) async {
    try {
      final id = await _repo.iniciarConversa(s.calouraId);
      if (mounted) await _abrir(papel, id, s.nome);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Não foi possível iniciar a conversa.')));
    }
  }

  Future<void> _sair() async {
    await _repo.sair();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
        context, ykeraRoute(const WelcomeScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(
        title: 'Ykera',
        actions: [
          // Ícone de invocação da Jacy
          IconButton(
            icon: const Icon(Icons.nightlight_round, color: Colors.white),
            tooltip: 'Falar com a Jacy',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (context) => const JacyChatSheet(),
              );
            },
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: _sair,
            icon: const Icon(Icons.logout),
            label: const Text('Sair'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<_Dados>(
        future: _futuro,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Erro ao carregar seus dados.'),
                  TextButton(
                      onPressed: _recarregar,
                      child: const Text('Tentar de novo')),
                ],
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = snap.data!;
          return RefreshIndicator(
            onRefresh: () async => _recarregar(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(children: [
                  const JacyAvatar(size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      d.papel == Papel.caloura
                          ? 'Oi! Aqui a veterana começa a conversa com você.'
                          : 'Oi! Veja calouras que combinam com você.',
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading:
                        const Icon(Icons.forum_outlined, color: AppColors.purple),
                    title: const Text('Fancafé'),
                    subtitle:
                        const Text('Eventos, dúvidas e alertas em tempo real'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        Navigator.push(context, ykeraRoute(const FancafeScreen())),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Suas conversas',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                if (d.conversas.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Nenhuma conversa ainda.'),
                  ),
                for (final c in d.conversas)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.chat_bubble_outline,
                          color: AppColors.purple),
                      title: Text(c.outraNome),
                      subtitle: Text('${c.mensagens} mensagens'),
                      onTap: () => _abrir(d.papel, c.id, c.outraNome),
                    ),
                  ),
                if (d.papel == Papel.veterana) ...[
                  const SizedBox(height: 24),
                  const Text('Calouras sugeridas',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  if (d.sugestoes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('Nenhuma caloura do seu curso por enquanto.'),
                    ),
                  for (final s in d.sugestoes)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.favorite_border,
                            color: AppColors.pink),
                        title: Text(s.nome),
                        subtitle: Text(
                            'Experiências em comum: ${s.score}'),
                        trailing: TextButton(
                          onPressed: () => _iniciar(d.papel, s),
                          child: const Text('Iniciar'),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 32),
                OutlinedButton.icon(
                  onPressed: _sair,
                  icon: const Icon(Icons.logout),
                  label: const Text('Sair da conta'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}