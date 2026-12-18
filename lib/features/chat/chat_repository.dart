import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'anexo_utils.dart';
import 'chat_rules.dart';
import '../auth/auth_repository.dart' show Papel;

class ConversaResumo {
  const ConversaResumo({
    required this.id,
    required this.outraNome,
    required this.outraPapel,
    required this.mensagens,
  });
  final String id, outraNome;
  final Papel outraPapel;
  final int mensagens;
}

class SugestaoMatch {
  const SugestaoMatch(
      {required this.calouraId, required this.nome, required this.score});
  final String calouraId, nome;
  final int score;
}

/// Acesso às conversas e mensagens no Supabase (com Realtime).
class ChatRepository {
  SupabaseClient get _db => Supabase.instance.client;

  String get meuId => _db.auth.currentUser!.id;

  Future<Papel> meuPapel() async {
    final r =
        await _db.from('profiles').select('papel').eq('id', meuId).single();
    return r['papel'] == 'veterana' ? Papel.veterana : Papel.caloura;
  }

  Future<List<ConversaResumo>> conversas() async {
    final rows = await _db.from('conversations').select(
        'id, caloura_id, message_count, '
        'caloura:profiles!caloura_id(nome), veterana:profiles!veterana_id(nome)');
    return rows.map<ConversaResumo>((r) {
      final souCaloura = r['caloura_id'] == meuId;
      final outro = (souCaloura ? r['veterana'] : r['caloura']) as Map;
      return ConversaResumo(
        id: r['id'] as String,
        outraNome: outro['nome'] as String,
        outraPapel: souCaloura ? Papel.veterana : Papel.caloura,
        mensagens: r['message_count'] as int,
      );
    }).toList();
  }

  /// IDs das calouras que já têm conversa com a veterana logada.
  Future<Set<String>> calourasEmConversa() async {
    final rows = await _db
        .from('conversations')
        .select('caloura_id')
        .eq('veterana_id', meuId);
    return {for (final r in rows) r['caloura_id'] as String};
  }

  /// Sugestões de mentoria para a veterana (calouras do mesmo curso, por score),
  /// excluindo quem já tem conversa.
  Future<List<SugestaoMatch>> sugestoes(Set<String> jaConversando) async {
    final matches = await _db
        .from('mentor_matches')
        .select('caloura_id, score')
        .eq('veterana_id', meuId)
        .order('score', ascending: false);
    final livres =
        matches.where((m) => !jaConversando.contains(m['caloura_id'])).toList();
    if (livres.isEmpty) return [];
    final perfis = await _db
        .from('profiles')
        .select('id, nome')
        .inFilter('id', livres.map((m) => m['caloura_id']).toList());
    final nomes = {for (final p in perfis) p['id']: p['nome'] as String};
    return livres
        .map((m) => SugestaoMatch(
              calouraId: m['caloura_id'] as String,
              nome: nomes[m['caloura_id']] ?? 'Caloura',
              score: m['score'] as int,
            ))
        .toList();
  }

  /// Somente veterana (garantido pelo RLS no banco).
  Future<String> iniciarConversa(String calouraId) async {
    final r = await _db
        .from('conversations')
        .insert({'caloura_id': calouraId, 'veterana_id': meuId})
        .select('id')
        .single();
    return r['id'] as String;
  }

  /// Mensagens em tempo real (Supabase Realtime).
  Stream<List<Map<String, dynamic>>> mensagens(String conversaId) => _db
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('conversation_id', conversaId)
      .order('created_at');

  Future<void> enviar(String conversaId, String texto) async {
    await _db.from('messages').insert({
      'conversation_id': conversaId,
      'sender_id': meuId,
      'body': texto,
    });
  }

  /// Envia um anexo (imagem, áudio ou arquivo): sobe o arquivo no bucket
  /// privado e cria a mensagem. Se a mensagem for recusada pelo banco (ex.:
  /// caloura tentando iniciar a conversa), remove o arquivo enviado.
  Future<void> enviarAnexo({
    required String conversaId,
    required TipoMensagem tipo,
    required Uint8List bytes,
    required String nome,
    required String mime,
    int? duracaoMs,
  }) async {
    if (!anexoDentroDoLimite(bytes.length)) {
      throw const FormatException('O anexo passa de 10 MB.');
    }
    final path =
        '$conversaId/${DateTime.now().microsecondsSinceEpoch}_${nomeSeguro(nome)}';
    await _db.storage.from('chat-anexos').uploadBinary(path, bytes,
        fileOptions: FileOptions(contentType: mime));
    try {
      await _db.from('messages').insert({
        'conversation_id': conversaId,
        'sender_id': meuId,
        'tipo': tipo.name,
        'anexo_path': path,
        'anexo_nome': nome,
        'anexo_mime': mime,
        'anexo_bytes': bytes.length,
        'anexo_duracao_ms': duracaoMs,
      });
    } catch (_) {
      try {
        await _db.storage.from('chat-anexos').remove([path]);
      } catch (_) {}
      rethrow;
    }
  }

  /// URL temporária (1 h) para abrir um anexo do bucket privado.
  Future<String> urlAnexo(String path) =>
      _db.storage.from('chat-anexos').createSignedUrl(path, 3600);

  /// Telefone da outra participante; nulo enquanto não for liberado.
  Future<String?> telefone(String conversaId) async {
    final r = await _db
        .rpc('get_contact_phone', params: {'p_conversation': conversaId});
    return r as String?;
  }

  Future<void> sair() => _db.auth.signOut();
}
