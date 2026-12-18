import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ykera_widgets.dart';
import 'fancafe_repository.dart';
import 'fancafe_rules.dart';

/// Ecrã para visualizar a imagem em tamanho real com zoom.
class VisorImagemCompleta extends StatelessWidget {
  final String url;
  const VisorImagemCompleta({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      extendBodyBehindAppBar: true,
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: Hero(
            tag: url,
            child: Image.network(url),
          ),
        ),
      ),
    );
  }
}

/// Cartão de um post no feed.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.souAutora,
    required this.onTap,
    this.onApagar,
  });
  final PostFancafe post;
  final bool souAutora;
  final VoidCallback? onTap;
  final VoidCallback? onApagar;

  Widget _construirAnexo(BuildContext context) {
    if (post.anexoUrl == null) return const SizedBox.shrink();

    // 1. Lógica da Foto
    if (post.tipoAnexo == 'foto') {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => VisorImagemCompleta(url: post.anexoUrl!),
              ),
            );
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 250),
              child: SizedBox(
                width: double.infinity,
                child: Hero(
                  tag: post.anexoUrl!,
                  child: Image.network(
                    post.anexoUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      padding: const EdgeInsets.all(16),
                      color: Colors.grey[200],
                      child: const Row(
                        children: [
                          Icon(Icons.broken_image, color: Colors.grey),
                          SizedBox(width: 8),
                          Text('Não foi possível carregar a imagem', 
                              style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // 2. Lógica do Vídeo (Leitor Embutido)
    if (post.tipoAnexo == 'video') {
      return LeitorVideoEmbutido(url: post.anexoUrl!);
    }

    // 3. Lógica para Áudios e Arquivos
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: InkWell(
        onTap: () async {
          final uri = Uri.parse(post.anexoUrl!);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } else {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Não foi possível abrir o anexo.')),
              );
            }
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.purple.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.purple.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(
                post.tipoAnexo == 'audio'
                    ? Icons.audiotrack
                    : Icons.insert_drive_file,
                color: AppColors.purple,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.tipoAnexo == 'audio' ? 'Ouvir Áudio' : 'Abrir Arquivo',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: AppColors.purple),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Toque para abrir externamente',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.purple.withValues(alpha: 0.7)),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.open_in_new, color: AppColors.purple, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final agora = DateTime.now();
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (post.jacy)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: JacyAvatar(size: 28),
                    ),
                  Expanded(
                    child: Text(post.autorNome,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  Text(tempoRelativo(post.criadoEm, agora),
                      style: const TextStyle(fontSize: 12)),
                  if (souAutora && onApagar != null)
                    PopupMenuButton<String>(
                      tooltip: 'Mais',
                      onSelected: (_) => onApagar!(),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'apagar', child: Text('Apagar')),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                children: [
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(post.topico.hashtag),
                  ),
                  if (post.localidadeNome != null)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.place_outlined, size: 16),
                      label: Text(post.localidadeNome!),
                    ),
                  if (post.risco)
                    const Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(Icons.warning_amber_rounded,
                          size: 16, color: Colors.deepOrange),
                      label: Text('Risco'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (post.corpo != '[${post.tipoAnexo}]') Text(post.corpo),
              
              _construirAnexo(context),
            ],
          ),
        ),
      ),
    );
  }
}

/// Faixa de alerta da Jacy.
class AlertaJacy extends StatelessWidget {
  const AlertaJacy({super.key, required this.post, required this.onDispensar});
  final PostFancafe post;
  final VoidCallback onDispensar;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey('alerta-${post.id}'),
      onDismissed: (_) => onDispensar(),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        decoration: BoxDecoration(
          color: AppColors.purple.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.check, color: AppColors.purple),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.purple.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.check, color: AppColors.purple),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: AppGradients.candy,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                  shape: BoxShape.circle, color: Colors.white),
              child: const JacyAvatar(size: 36),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Alerta da Jacy${post.localidadeNome != null ? ' · ${post.localidadeNome}' : ''}',
                    style: AppTheme.falaJacy.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(post.corpo, style: AppTheme.falaJacy),
                  const SizedBox(height: 6),
                  const Text('Deslize para dispensar',
                      style: TextStyle(color: Colors.white70, fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tela de um post, com respostas em tempo real.
class PostScreen extends StatefulWidget {
  const PostScreen({
    super.key,
    required this.post,
    required this.repo,
    required this.nomes,
  });
  final PostFancafe post;
  final FancafeRepository repo;
  final NomesCache nomes;

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  final _controller = TextEditingController();
  late final Stream<List<Map<String, dynamic>>> _stream =
      widget.repo.respostas(widget.post.id);
  bool _enviando = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _responder() async {
    final texto = _controller.text.trim();
    if (texto.isEmpty) return;
    setState(() => _enviando = true);
    try {
      await widget.repo.responder(widget.post.id, texto);
      _controller.clear();
    } on PostgrestException catch (e) {
      _aviso(e.message);
    } catch (_) {
      _aviso('Não foi possível responder. Verifique sua conexão.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  void _aviso(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(title: widget.post.topico.hashtag),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _stream,
              builder: (context, snap) {
                final rows = [...(snap.data ?? const [])]
                  ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
                widget.nomes
                    .carregar(rows.map((r) => r['autor_id'] as String?))
                    .then((novo) {
                  if (novo && mounted) setState(() {});
                });
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    PostCard(
                        post: widget.post, souAutora: false, onTap: null),
                    const SizedBox(height: 8),
                    Text('Respostas (${rows.length})',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (snap.hasError)
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('Erro ao carregar as respostas.'),
                      ),
                    for (final r in rows)
                      Card(
                        child: ListTile(
                          title: Text(
                              widget.nomes.nome(r['autor_id'] as String?),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 13)),
                          subtitle: Text(r['corpo'] as String),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      onSubmitted: (_) => _responder(),
                      decoration:
                          const InputDecoration(hintText: 'Escreva uma resposta'),
                    ),
                  ),
                  IconButton(
                    onPressed: _enviando ? null : _responder,
                    icon: const Icon(Icons.send, color: AppColors.purple),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LeitorVideoEmbutido extends StatefulWidget {
  final String url;
  const LeitorVideoEmbutido({super.key, required this.url});

  @override
  State<LeitorVideoEmbutido> createState() => _LeitorVideoEmbutidoState();
}

class _LeitorVideoEmbutidoState extends State<LeitorVideoEmbutido> {
  late VideoPlayerController _controller;
  bool _inicializado = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (mounted) {
          setState(() => _inicializado = true);
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_inicializado) {
      return Container(
        height: 200,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.purple.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const CircularProgressIndicator(),
      );
    }
    
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: _controller.value.aspectRatio,
          child: Stack(
            alignment: Alignment.center,
            children: [
              VideoPlayer(_controller),
              IconButton(
                iconSize: 54,
                color: Colors.white.withValues(alpha: 0.8),
                icon: Icon(
                  _controller.value.isPlaying 
                      ? Icons.pause_circle_filled 
                      : Icons.play_circle_fill,
                ),
                onPressed: () {
                  setState(() {
                    _controller.value.isPlaying ? _controller.pause() : _controller.play();
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}