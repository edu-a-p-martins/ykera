import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:video_compress/video_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ykera_widgets.dart';
import 'fancafe_repository.dart';
import 'fancafe_rules.dart';

/// Formulário de novo post com suporte a anexos (aberto como bottom sheet).
class NovoPostSheet extends StatefulWidget {
  const NovoPostSheet({super.key, required this.repo, required this.localidades});
  final FancafeRepository repo;
  final List<Localidade> localidades;

  @override
  State<NovoPostSheet> createState() => _NovoPostSheetState();
}

class _NovoPostSheetState extends State<NovoPostSheet> {
  final _corpo = TextEditingController();
  Topico _topico = Topico.eventos;
  int? _localidadeId;
  bool _risco = false;
  bool _enviando = false;
  bool _comprimindoVideo = false;

  // Estados para o anexo
  File? _arquivoAnexado;
  String? _tipoAnexo; // 'foto', 'video', 'audio', 'arquivo'
  String? _nomeArquivoAnexado;

  @override
  void dispose() {
    _corpo.dispose();
    super.dispose();
  }

  void _aviso(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  /// Selecionar imagem (foto) da galeria ou câmara
  Future<void> _selecionarFoto() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _arquivoAnexado = File(pickedFile.path);
        _tipoAnexo = 'foto';
        _nomeArquivoAnexado = pickedFile.name;
      });
    }
  }

  /// Selecionar e comprimir vídeo (ignora compressão no Windows)
  Future<void> _selecionarVideo() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickVideo(source: ImageSource.gallery);
    
    if (pickedFile != null) {
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        setState(() {
          _arquivoAnexado = File(pickedFile.path);
          _tipoAnexo = 'video';
          _nomeArquivoAnexado = pickedFile.name;
        });
        return;
      }

      setState(() => _comprimindoVideo = true);

      try {
        final info = await VideoCompress.compressVideo(
          pickedFile.path,
          quality: VideoQuality.DefaultQuality,
          deleteOrigin: false,
        );

        if (info != null && info.file != null) {
          setState(() {
            _arquivoAnexado = info.file;
            _tipoAnexo = 'video';
            _nomeArquivoAnexado = pickedFile.name;
          });
        } else {
          setState(() {
            _arquivoAnexado = File(pickedFile.path);
            _tipoAnexo = 'video';
            _nomeArquivoAnexado = pickedFile.name;
          });
        }
      } catch (e) {
        _aviso('Erro ao comprimir o vídeo. Anexando o original.');
        setState(() {
          _arquivoAnexado = File(pickedFile.path);
          _tipoAnexo = 'video';
          _nomeArquivoAnexado = pickedFile.name;
        });
      } finally {
        if (mounted) setState(() => _comprimindoVideo = false);
      }
    }
  }

  /// Selecionar arquivos gerais (áudio, pdf, docs leves)
  Future<void> _selecionarArquivoGeral() async {
    final result = await FilePicker.pickFiles(
      type: FileType.any,
    );
    
    if (result != null && result.isNotEmpty && result.first.path != null) {
      final fileInfo = result.first;
      final path = fileInfo.path!;
      final extensao = path.split('.').last.toLowerCase();
      
      String tipo = 'arquivo';
      if (['mp3', 'wav', 'm4a', 'aac'].contains(extensao)) {
        tipo = 'audio';
      }

      setState(() {
        _arquivoAnexado = File(path);
        _tipoAnexo = tipo;
        _nomeArquivoAnexado = fileInfo.name;
      });
    }
  }

  void _removerAnexo() {
    setState(() {
      _arquivoAnexado = null;
      _tipoAnexo = null;
      _nomeArquivoAnexado = null;
    });
  }

  Future<void> _publicar() async {
    final texto = _corpo.text.trim();
    if (texto.isEmpty && _arquivoAnexado == null) {
      _aviso('Escreva alguma coisa ou adicione um anexo para publicar.');
      return;
    }
    final comRisco = _topico == Topico.alertas && _risco;
    if (comRisco && _localidadeId == null) {
      _aviso('Escolha a localidade da situação de risco.');
      return;
    }

    setState(() => _enviando = true);
    try {
      String? urlAnexo;
      
      if (_arquivoAnexado != null) {
        urlAnexo = await widget.repo.fazerUploadAnexo(_arquivoAnexado!);
        if (urlAnexo == null) {
          _aviso('Erro ao enviar o anexo. Tente novamente.');
          setState(() => _enviando = false);
          return;
        }
      }

      await widget.repo.criarPost(
        topico: _topico,
        corpo: texto.isEmpty ? '[$_tipoAnexo]' : texto,
        localidadeId: _topico == Topico.alertas ? _localidadeId : null,
        risco: comRisco,
        anexoUrl: urlAnexo,
        tipoAnexo: _tipoAnexo,
      );

      if (mounted) Navigator.pop(context);
    } on PostgrestException catch (e) {
      _aviso(e.message);
    } catch (_) {
      _aviso('Não foi possível publicar. Verifique sua conexão.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Novo post',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final t in Topico.values)
                  ChoiceChip(
                    label: Text(t.hashtag),
                    selected: _topico == t,
                    selectedColor: AppColors.purple.withValues(alpha: 0.25),
                    onSelected: (_) => setState(() {
                      _topico = t;
                      if (t != Topico.alertas) {
                        _risco = false;
                        _localidadeId = null;
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _corpo,
              maxLines: 4,
              maxLength: 1000,
              decoration: const InputDecoration(
                hintText: 'Escreva aqui ou partilhe algo com as tuas irmãs…',
              ),
            ),
            
            if (_arquivoAnexado != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.purple.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      _tipoAnexo == 'foto'
                          ? Icons.image
                          : _tipoAnexo == 'video'
                              ? Icons.videocam
                              : _tipoAnexo == 'audio'
                                  ? Icons.audiotrack
                                  : Icons.insert_drive_file,
                      color: AppColors.purple,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _nomeArquivoAnexado ?? 'Arquivo anexado',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.red),
                      onPressed: _removerAnexo,
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 8),
            if (_comprimindoVideo)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 20, 
                      height: 20, 
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.purple),
                    ),
                    const SizedBox(width: 12),
                    Text('A comprimir o vídeo...', 
                        style: TextStyle(color: AppColors.purple.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
                  ],
                ),
              )
            else
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.image_outlined, color: AppColors.purple),
                    tooltip: 'Adicionar Foto',
                    onPressed: _selecionarFoto,
                  ),
                  IconButton(
                    icon: const Icon(Icons.videocam_outlined, color: AppColors.purple),
                    tooltip: 'Adicionar Vídeo',
                    onPressed: _selecionarVideo,
                  ),
                  IconButton(
                    icon: const Icon(Icons.attach_file, color: AppColors.purple),
                    tooltip: 'Adicionar Arquivo / Áudio',
                    onPressed: _selecionarArquivoGeral,
                  ),
                ],
              ),

            if (_topico == Topico.alertas) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                initialValue: _localidadeId,
                decoration: const InputDecoration(labelText: 'Localidade'),
                items: [
                  for (final l in widget.localidades)
                    DropdownMenuItem(value: l.id, child: Text(l.nome)),
                ],
                onChanged: (v) => setState(() => _localidadeId = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.purple,
                title: const Text('Situação de risco'),
                subtitle: const Text(
                    'Se várias usuárias relatarem na mesma localidade, a Jacy publica um alerta.'),
                value: _risco,
                onChanged: (v) => setState(() => _risco = v),
              ),
            ],
            const SizedBox(height: 16),
            GradientButton(
              label: _enviando ? 'Publicando…' : 'Publicar',
              onPressed: (_enviando || _comprimindoVideo) ? null : _publicar,
            ),
          ],
        ),
      ),
    );
  }
}