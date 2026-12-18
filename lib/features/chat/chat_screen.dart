import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:mime/mime.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgrestException, StorageException;
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ykera_widgets.dart';
import '../auth/auth_repository.dart' show Papel;
import 'anexo_utils.dart';
import 'chat_repository.dart';
import 'chat_rules.dart';
import 'mensagem_widgets.dart';

/// Tela de chat em tempo real. O bloqueio da caloura é aplicado aqui (campo
/// desativado) e também no banco (trigger).
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversaId,
    required this.meuPapel,
    required this.titulo,
  });
  final String conversaId, titulo;
  final Papel meuPapel;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _repo = ChatRepository();
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final _gravador = AudioRecorder();
  late final Stream<List<Map<String, dynamic>>> _stream =
      _repo.mensagens(widget.conversaId);
  String? _telefone;
  bool _buscandoTelefone = false;
  bool _enviandoAnexo = false;
  bool _gravando = false;
  String? _caminhoGravacao;
  final _cronometro = Stopwatch();
  Timer? _tique;
  int _ultimoTotal = 0;

  Papel get _outroPapel =>
      widget.meuPapel == Papel.caloura ? Papel.veterana : Papel.caloura;

  @override
  void dispose() {
    _tique?.cancel();
    _controller.dispose();
    _scroll.dispose();
    _gravador.dispose();
    super.dispose();
  }

  /// Mensagens em ordem cronológica (mais antiga primeiro), pelo id crescente.
  List<Mensagem> _converter(List<Map<String, dynamic>> rows) {
    final ordenadas = [...rows]
      ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    return ordenadas
        .map((r) => Mensagem(
              autoraPapel:
                  r['sender_id'] == _repo.meuId ? widget.meuPapel : _outroPapel,
              texto: (r['body'] as String?) ?? '',
              tipo: tipoPorNome(r['tipo'] as String?),
              anexoPath: r['anexo_path'] as String?,
              anexoNome: r['anexo_nome'] as String?,
              anexoBytes: r['anexo_bytes'] as int?,
              duracaoMs: r['anexo_duracao_ms'] as int?,
            ))
        .toList();
  }

  /// Rola para a mensagem mais recente quando chega mensagem nova.
  void _rolarParaOFim(int total) {
    if (total == _ultimoTotal) return;
    final primeira = _ultimoTotal == 0;
    _ultimoTotal = total;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final fim = _scroll.position.maxScrollExtent;
      if (primeira) {
        _scroll.jumpTo(fim);
      } else {
        _scroll.animateTo(fim,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _buscarTelefone() async {
    if (_buscandoTelefone || _telefone != null) return;
    _buscandoTelefone = true;
    try {
      final t = await _repo.telefone(widget.conversaId);
      if (mounted && t != null) setState(() => _telefone = t);
    } catch (_) {
      // tenta de novo na próxima atualização
    } finally {
      _buscandoTelefone = false;
    }
  }

  void _aviso(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _enviarTexto(List<Mensagem> atuais) async {
    final texto = _controller.text.trim();
    if (texto.isEmpty || !podeEscrever(widget.meuPapel, atuais)) return;
    _controller.clear();
    try {
      await _repo.enviar(widget.conversaId, texto);
    } on PostgrestException catch (e) {
      _controller.text = texto;
      _aviso(e.message);
    } catch (_) {
      _controller.text = texto;
      _aviso('Não foi possível enviar. Verifique sua conexão.');
    }
  }

  /// Envia um anexo mostrando o progresso e tratando os erros comuns.
  Future<void> _enviarAnexo({
    required TipoMensagem tipo,
    required Uint8List bytes,
    required String nome,
    required String mime,
    int? duracaoMs,
  }) async {
    setState(() => _enviandoAnexo = true);
    try {
      await _repo.enviarAnexo(
        conversaId: widget.conversaId,
        tipo: tipo,
        bytes: bytes,
        nome: nome,
        mime: mime,
        duracaoMs: duracaoMs,
      );
    } on FormatException catch (e) {
      _aviso(e.message);
    } on PostgrestException catch (e) {
      _aviso(e.message);
    } on StorageException catch (e) {
      _aviso('Erro ao enviar o arquivo: ${e.message}');
    } catch (_) {
      _aviso('Não foi possível enviar o anexo. Verifique sua conexão.');
    } finally {
      if (mounted) setState(() => _enviandoAnexo = false);
    }
  }

  Future<void> _escolherImagem() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
    );
    if (result == null || result.isEmpty || result.first.path == null) return;
    try {
      final fileInfo = result.first;
      final f = File(fileInfo.path!);
      final nome = fileInfo.name;
      final original = await f.readAsBytes();
      final comprimida = await comprimirImagem(original);
      final ehJpg = comprimida.length != original.length;
      await _enviarAnexo(
        tipo: TipoMensagem.imagem,
        bytes: comprimida,
        nome: ehJpg ? nomeJpg(nome) : nome,
        mime: ehJpg ? 'image/jpeg' : (lookupMimeType(nome) ?? 'image/jpeg'),
      );
    } catch (_) {
      _aviso('Não foi possível ler a imagem.');
    }
  }

  Future<void> _escolherArquivo() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'txt', 'zip', 'xls', 'xlsx'],
    );
    if (result == null || result.isEmpty || result.first.path == null) return;
    try {
      final fileInfo = result.first;
      final f = File(fileInfo.path!);
      final nome = fileInfo.name;
      final bytes = await f.readAsBytes();
      await _enviarAnexo(
        tipo: TipoMensagem.arquivo,
        bytes: bytes,
        nome: nome,
        mime: lookupMimeType(nome) ?? 'application/octet-stream',
      );
    } catch (_) {
      _aviso('Não foi possível ler o arquivo.');
    }
  }

  Future<void> _iniciarGravacao() async {
    try {
      if (!await _gravador.hasPermission()) {
        _aviso('Permita o uso do microfone para gravar áudio.');
        return;
      }
      final dir = await getTemporaryDirectory();
      final caminho =
          '${dir.path}${Platform.pathSeparator}ykera_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await _gravador.start(const RecordConfig(encoder: AudioEncoder.aacLc),
          path: caminho);
      _caminhoGravacao = caminho;
      _cronometro
        ..reset()
        ..start();
      _tique = Timer.periodic(
          const Duration(milliseconds: 500), (_) => setState(() {}));
      setState(() => _gravando = true);
    } catch (_) {
      _aviso('Não foi possível iniciar a gravação.');
    }
  }

  Future<void> _pararGravacao({required bool enviar}) async {
    _tique?.cancel();
    _cronometro.stop();
    final duracao = _cronometro.elapsedMilliseconds;
    setState(() => _gravando = false);
    String? caminho;
    try {
      caminho = await _gravador.stop() ?? _caminhoGravacao;
    } catch (_) {
      caminho = _caminhoGravacao;
    }
    if (caminho == null) return;
    final arquivo = File(caminho);
    try {
      if (enviar && duracao >= 500) {
        final bytes = await arquivo.readAsBytes();
        await _enviarAnexo(
          tipo: TipoMensagem.audio,
          bytes: bytes,
          nome: 'audio_${DateTime.now().millisecondsSinceEpoch}.m4a',
          mime: 'audio/mp4',
          duracaoMs: duracao,
        );
      }
    } finally {
      try {
        await arquivo.delete();
      } catch (_) {}
    }
  }

  Widget _barraDeEntrada(bool liberado, List<Mensagem> mensagens) {
    if (_gravando) {
      return Row(
        children: [
          IconButton(
            tooltip: 'Cancelar gravação',
            onPressed: () => _pararGravacao(enviar: false),
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
          ),
          const Icon(Icons.fiber_manual_record, color: Colors.redAccent),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
                'Gravando… ${formatarDuracao(_cronometro.elapsedMilliseconds)}'),
          ),
          IconButton(
            tooltip: 'Enviar áudio',
            onPressed: () => _pararGravacao(enviar: true),
            icon: const Icon(Icons.send, color: AppColors.purple),
          ),
        ],
      );
    }
    return Row(
      children: [
        PopupMenuButton<String>(
          tooltip: 'Anexar',
          enabled: liberado && !_enviandoAnexo,
          icon: const Icon(Icons.attach_file, color: AppColors.purple),
          onSelected: (v) =>
              v == 'imagem' ? _escolherImagem() : _escolherArquivo(),
          itemBuilder: (_) => const [
            PopupMenuItem(
                value: 'imagem',
                child: ListTile(
                    leading: Icon(Icons.image_outlined),
                    title: Text('Imagem'))),
            PopupMenuItem(
                value: 'arquivo',
                child: ListTile(
                    leading: Icon(Icons.insert_drive_file_outlined),
                    title: Text('Arquivo'))),
          ],
        ),
        Expanded(
          child: TextField(
            controller: _controller,
            enabled: liberado,
            onSubmitted: (_) => _enviarTexto(mensagens),
            decoration: InputDecoration(
              hintText: liberado
                  ? 'Escreva uma mensagem'
                  : 'Aguarde a veterana iniciar a conversa',
            ),
          ),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (_, v, _) {
            final temTexto = v.text.trim().isNotEmpty;
            return IconButton(
              tooltip: temTexto ? 'Enviar' : 'Gravar áudio',
              onPressed: !liberado || _enviandoAnexo
                  ? null
                  : (temTexto
                      ? () => _enviarTexto(mensagens)
                      : _iniciarGravacao),
              icon: Icon(temTexto ? Icons.send : Icons.mic,
                  color: AppColors.purple),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(title: widget.titulo),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Erro ao carregar a conversa.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final mensagens = _converter(snap.data!);
          final liberado = podeEscrever(widget.meuPapel, mensagens);
          if (telefoneRevelado(mensagens)) _buscarTelefone();
          _rolarParaOFim(mensagens.length);
          return Column(
            children: [
              if (_telefone != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  color: AppColors.pink.withValues(alpha: 0.2),
                  child: Text('Telefone liberado: $_telefone'),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'Telefone oculto · ${mensagens.length}/$patamarTelefone mensagens',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  controller: _scroll,
                  // Estilo WhatsApp: mais antiga em cima, mais recente embaixo.
                  padding: const EdgeInsets.all(16),
                  itemCount: mensagens.length,
                  itemBuilder: (_, i) {
                    final m = mensagens[i];
                    final minha = m.autoraPapel == widget.meuPapel;
                    return Align(
                      alignment:
                          minha ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          gradient: minha ? AppGradients.candy : null,
                          color: minha ? null : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: ConteudoMensagem(
                            mensagem: m, repo: _repo, minha: minha),
                      ),
                    );
                  },
                ),
              ),
              if (_enviandoAnexo) const LinearProgressIndicator(),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const JacyAvatar(size: 36),
                      const SizedBox(width: 8),
                      Expanded(child: _barraDeEntrada(liberado, mensagens)),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}