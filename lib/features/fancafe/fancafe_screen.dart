import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ykera_widgets.dart';
import '../auth/welcome_screen.dart' show ykeraRoute;
import 'fancafe_repository.dart';
import 'fancafe_rules.dart';
import 'novo_post_sheet.dart';
import 'post_widgets.dart';
import '../jacy/jacy_chat_sheet.dart'; // <-- Importação da Jacy

/// Fancafé: fórum em tempo real com tópicos e alertas da Jacy no topo.
class FancafeScreen extends StatefulWidget {
  const FancafeScreen({super.key});
  @override
  State<FancafeScreen> createState() => _FancafeScreenState();
}

class _FancafeScreenState extends State<FancafeScreen> {
  final _repo = FancafeRepository();
  final _nomes = NomesCache();
  late final Stream<List<Map<String, dynamic>>> _stream = _repo.posts();

  List<Localidade> _localidades = [];
  Set<int> _dispensados = {};
  Topico? _filtro;
  bool _carregandoBase = true;
  String? _erroBase;

  @override
  void initState() {
    super.initState();
    _carregarBase();
  }

  Future<void> _carregarBase() async {
    try {
      final l = await _repo.localidades();
      final d = await _repo.dispensados();
      if (!mounted) return;
      setState(() {
        _localidades = l;
        _dispensados = d;
        _carregandoBase = false;
        _erroBase = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregandoBase = false;
        _erroBase = 'Não foi possível carregar o Fancafé. '
            'Confira se a migration do Fancafé foi aplicada no Supabase.';
      });
    }
  }

  String? _nomeLocalidade(int? id) {
    for (final l in _localidades) {
      if (l.id == id) return l.nome;
    }
    return null;
  }

  List<PostFancafe> _converter(List<Map<String, dynamic>> rows) => rows
      .map((m) => PostFancafe.fromMap(
            m,
            nomeDe: _nomes.nome,
            localidadeDe: _nomeLocalidade,
          ))
      .toList();

  void _aviso(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _dispensar(int id) async {
    setState(() => _dispensados = {..._dispensados, id});
    try {
      await _repo.dispensar(id);
    } catch (_) {
      _aviso('Não foi possível salvar a dispensa do alerta.');
    }
  }

  Future<void> _apagar(PostFancafe p) async {
    try {
      await _repo.apagarPost(p.id);
    } catch (_) {
      _aviso('Não foi possível apagar o post.');
    }
  }

  Future<void> _novoPost() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => NovoPostSheet(repo: _repo, localidades: _localidades),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(
        title: 'Fancafé',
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
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: _carregandoBase || _erroBase != null
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.purple,
              foregroundColor: Colors.white,
              onPressed: _novoPost,
              icon: const Icon(Icons.edit),
              label: const Text('Novo post'),
            ),
      body: _carregandoBase
          ? const Center(child: CircularProgressIndicator())
          : _erroBase != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_erroBase!, textAlign: TextAlign.center),
                        TextButton(
                            onPressed: () {
                              setState(() => _carregandoBase = true);
                              _carregarBase();
                            },
                            child: const Text('Tentar de novo')),
                      ],
                    ),
                  ),
                )
              : _feed(),
    );
  }

  Widget _feed() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(child: Text('Erro ao carregar o Fancafé.'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snap.data!;
        _nomes.carregar(rows.map((r) => r['autor_id'] as String?)).then((novo) {
          if (novo && mounted) setState(() {});
        });
        final agora = DateTime.now();
        final posts = _converter(rows);
        final alertas = alertasAtivos(posts, _dispensados, agora);
        final feed = filtrarFeed(posts, _filtro, agora);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            // Alertas da Jacy no topo (deslize para dispensar)
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              child: Column(
                children: [
                  for (final a in alertas)
                    AlertaJacy(post: a, onDispensar: () => _dispensar(a.id)),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('Todos'),
                      selected: _filtro == null,
                      selectedColor: AppColors.purple.withValues(alpha: 0.25),
                      onSelected: (_) => setState(() => _filtro = null),
                    ),
                  ),
                  for (final t in Topico.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(t.hashtag),
                        selected: _filtro == t,
                        selectedColor: AppColors.purple.withValues(alpha: 0.25),
                        onSelected: (_) => setState(() => _filtro = t),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (feed.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: Text('Nenhum post por aqui ainda.')),
              ),
            for (final p in feed)
              PostCard(
                post: p,
                souAutora: p.autorId == _repo.meuId,
                onApagar: () => _apagar(p),
                onTap: () => Navigator.push(
                  context,
                  ykeraRoute(
                      PostScreen(post: p, repo: _repo, nomes: _nomes)),
                ),
              ),
          ],
        );
      },
    );
  }
}