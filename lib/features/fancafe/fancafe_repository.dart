import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'fancafe_rules.dart';

class NomesCache {
  final Map<String, String> _nomes = {};

  String nome(String? id) => id == null ? 'Usuária' : (_nomes[id] ?? 'Usuária');

  Future<bool> carregar(Iterable<String?> ids) async {
    final faltam =
        ids.whereType<String>().where((i) => !_nomes.containsKey(i)).toSet();
    if (faltam.isEmpty) return false;
    final rows = await Supabase.instance.client
        .from('profiles')
        .select('id, nome')
        .inFilter('id', faltam.toList());
    for (final r in rows) {
      _nomes[r['id'] as String] = r['nome'] as String;
    }
    return rows.isNotEmpty;
  }
}

class FancafeRepository {
  SupabaseClient get _db => Supabase.instance.client;

  String get meuId => _db.auth.currentUser!.id;

  Future<List<Localidade>> localidades() async {
    final rows = await _db.from('localidades').select('id, nome').order('nome');
    return rows
        .map<Localidade>((r) => Localidade(r['id'] as int, r['nome'] as String))
        .toList();
  }

  Stream<List<Map<String, dynamic>>> posts() => _db
      .from('fancafe_posts')
      .stream(primaryKey: ['id'])
      .order('created_at', ascending: false)
      .limit(100);

  Stream<List<Map<String, dynamic>>> respostas(int postId) => _db
      .from('fancafe_respostas')
      .stream(primaryKey: ['id'])
      .eq('post_id', postId)
      .order('created_at');

  /// Faz o upload de um arquivo para o bucket do Supabase Storage
  Future<String?> fazerUploadAnexo(File arquivo) async {
    try {
      final extensao = arquivo.path.split('.').last;
      final nomeArquivo = '${DateTime.now().millisecondsSinceEpoch}_$meuId.$extensao';
      final caminho = 'anexos/$nomeArquivo';

      await _db.storage.from('FANCAFE').upload(caminho, arquivo);
      return _db.storage.from('FANCAFE').getPublicUrl(caminho);
    } catch (_) {
      return null;
    }
  }

  Future<void> criarPost({
    required Topico topico,
    required String corpo,
    int? localidadeId,
    bool risco = false,
    String? anexoUrl,
    String? tipoAnexo, // 'foto', 'video', 'audio', 'arquivo'
  }) async {
    await _db.from('fancafe_posts').insert({
      'autor_id': meuId,
      'topico': topico.name,
      'corpo': corpo,
      'localidade_id': localidadeId,
      'risco': risco,
      'anexo_url': anexoUrl,
      'tipo_anexo': tipoAnexo,
    });
  }

  Future<void> apagarPost(int id) async {
    await _db.from('fancafe_posts').delete().eq('id', id);
  }

  Future<void> responder(int postId, String corpo, {String? anexoUrl, String? tipoAnexo}) async {
    await _db.from('fancafe_respostas').insert({
      'post_id': postId,
      'autor_id': meuId,
      'corpo': corpo,
      'anexo_url': anexoUrl,
      'tipo_anexo': tipoAnexo,
    });
  }

  Future<Set<int>> dispensados() async {
    final rows = await _db
        .from('fancafe_dispensados')
        .select('post_id')
        .eq('user_id', meuId);
    return {for (final r in rows) r['post_id'] as int};
  }

  Future<void> dispensar(int postId) async {
    await _db.from('fancafe_dispensados').upsert(
      {'user_id': meuId, 'post_id': postId},
      onConflict: 'user_id,post_id',
    );
  }
}