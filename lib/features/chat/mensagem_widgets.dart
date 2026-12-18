import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import 'anexo_utils.dart';
import 'chat_repository.dart';
import 'chat_rules.dart';

/// Conteúdo de uma mensagem (texto, imagem, áudio ou arquivo).
class ConteudoMensagem extends StatelessWidget {
  const ConteudoMensagem({
    super.key,
    required this.mensagem,
    required this.repo,
    required this.minha,
  });
  final Mensagem mensagem;
  final ChatRepository repo;
  final bool minha;

  Color get _cor => minha ? Colors.white : AppColors.ink;

  @override
  Widget build(BuildContext context) {
    switch (mensagem.tipo) {
      case TipoMensagem.texto:
        return Text(mensagem.texto, style: TextStyle(color: _cor));
      case TipoMensagem.imagem:
        return _ImagemAnexo(mensagem: mensagem, repo: repo);
      case TipoMensagem.audio:
        return _AudioAnexo(mensagem: mensagem, repo: repo, cor: _cor);
      case TipoMensagem.arquivo:
        return _ArquivoAnexo(mensagem: mensagem, repo: repo, cor: _cor);
    }
  }
}

class _ImagemAnexo extends StatelessWidget {
  const _ImagemAnexo({required this.mensagem, required this.repo});
  final Mensagem mensagem;
  final ChatRepository repo;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: repo.urlAnexo(mensagem.anexoPath!),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const SizedBox(
              width: 200,
              height: 140,
              child: Center(child: CircularProgressIndicator()));
        }
        final url = snap.data!;
        return GestureDetector(
          onTap: () => showDialog(
            context: context,
            builder: (_) => Dialog(
              child: InteractiveViewer(child: Image.network(url)),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              url,
              width: 220,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Padding(
                padding: EdgeInsets.all(8),
                child: Text('Não foi possível carregar a imagem.'),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ArquivoAnexo extends StatelessWidget {
  const _ArquivoAnexo(
      {required this.mensagem, required this.repo, required this.cor});
  final Mensagem mensagem;
  final ChatRepository repo;
  final Color cor;

  Future<void> _abrir(BuildContext context) async {
    try {
      final url = await repo.urlAnexo(mensagem.anexoPath!);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível abrir o arquivo.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _abrir(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.insert_drive_file_outlined, color: cor),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(mensagem.anexoNome ?? 'Arquivo',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: cor, decoration: TextDecoration.underline)),
                  if (mensagem.anexoBytes != null)
                    Text(formatarTamanho(mensagem.anexoBytes!),
                        style: TextStyle(
                            color: cor.withValues(alpha: 0.8), fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioAnexo extends StatefulWidget {
  const _AudioAnexo(
      {required this.mensagem, required this.repo, required this.cor});
  final Mensagem mensagem;
  final ChatRepository repo;
  final Color cor;

  @override
  State<_AudioAnexo> createState() => _AudioAnexoState();
}

class _AudioAnexoState extends State<_AudioAnexo> {
  final _player = AudioPlayer();
  final List<StreamSubscription> _subs = [];
  bool _tocando = false, _carregando = false;
  Duration _posicao = Duration.zero;
  Duration? _total;

  @override
  void initState() {
    super.initState();
    if (widget.mensagem.duracaoMs != null) {
      _total = Duration(milliseconds: widget.mensagem.duracaoMs!);
    }
    _subs.add(_player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _tocando = s == PlayerState.playing);
    }));
    _subs.add(_player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _posicao = p);
    }));
    _subs.add(_player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _total = d);
    }));
    _subs.add(_player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _posicao = Duration.zero);
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  Future<void> _alternar() async {
    if (_tocando) {
      await _player.pause();
      return;
    }
    if (_posicao > Duration.zero) {
      await _player.resume();
      return;
    }
    setState(() => _carregando = true);
    try {
      final url = await widget.repo.urlAnexo(widget.mensagem.anexoPath!);
      await _player.play(UrlSource(url));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Não foi possível tocar o áudio.')));
      }
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalMs = _total?.inMilliseconds ?? 0;
    final progresso =
        totalMs > 0 ? (_posicao.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0;
    return SizedBox(
      width: 220,
      child: Row(
        children: [
          _carregando
              ? const SizedBox(
                  width: 32,
                  height: 32,
                  child: Padding(
                      padding: EdgeInsets.all(6),
                      child: CircularProgressIndicator(strokeWidth: 2)))
              : IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: _alternar,
                  icon: Icon(
                      _tocando
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill,
                      size: 32,
                      color: widget.cor),
                ),
          const SizedBox(width: 8),
          Expanded(
            child: LinearProgressIndicator(
              value: progresso,
              color: widget.cor,
              backgroundColor: widget.cor.withValues(alpha: 0.3),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatarDuracao(
                (_tocando || _posicao > Duration.zero
                        ? _posicao
                        : (_total ?? Duration.zero))
                    .inMilliseconds),
            style: TextStyle(color: widget.cor, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
