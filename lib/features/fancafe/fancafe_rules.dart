/// Tópicos do Fancafé (valor no banco = `name`).
enum Topico {
  eventos('Eventos'),
  duvidas('Dúvidas'),
  alertas('Alertas');

  const Topico(this.nome);
  final String nome;
  String get hashtag => '#$nome';
}

Topico topicoPorNome(String? valor) => Topico.values.firstWhere(
      (t) => t.name == valor,
      orElse: () => Topico.eventos,
    );

class Localidade {
  const Localidade(this.id, this.nome);
  final int id;
  final String nome;
}

class PostFancafe {
  const PostFancafe({
    required this.id,
    required this.autorId,
    required this.autorNome,
    required this.topico,
    required this.corpo,
    required this.criadoEm,
    this.localidadeNome,
    this.risco = false,
    this.jacy = false,
    this.fixadoAte,
    this.anexoUrl,
    this.tipoAnexo,
  });

  final int id;
  final String? autorId;
  final String autorNome, corpo;
  final Topico topico;
  final DateTime criadoEm;
  final String? localidadeNome;
  final bool risco, jacy;
  final DateTime? fixadoAte;
  final String? anexoUrl;
  final String? tipoAnexo;

  bool ativoEm(DateTime agora) =>
      jacy && fixadoAte != null && fixadoAte!.isAfter(agora);

  factory PostFancafe.fromMap(
    Map<String, dynamic> m, {
    required String Function(String? autorId) nomeDe,
    required String? Function(int? localidadeId) localidadeDe,
  }) {
    final jacy = m['jacy'] as bool? ?? false;
    return PostFancafe(
      id: m['id'] as int,
      autorId: m['autor_id'] as String?,
      autorNome: jacy ? 'Jacy' : nomeDe(m['autor_id'] as String?),
      topico: topicoPorNome(m['topico'] as String?),
      corpo: m['corpo'] as String,
      criadoEm: DateTime.parse(m['created_at'] as String).toLocal(),
      localidadeNome: localidadeDe(m['localidade_id'] as int?),
      risco: m['risco'] as bool? ?? false,
      jacy: jacy,
      fixadoAte: m['fixado_ate'] == null
          ? null
          : DateTime.parse(m['fixado_ate'] as String).toLocal(),
      anexoUrl: m['anexo_url'] as String?,
      tipoAnexo: m['tipo_anexo'] as String?,
    );
  }
}
/// Alertas da Jacy ativos e que a usuária ainda não dispensou (mais novo primeiro).
List<PostFancafe> alertasAtivos(
  List<PostFancafe> posts,
  Set<int> dispensados,
  DateTime agora,
) =>
    (posts
            .where((p) => p.ativoEm(agora) && !dispensados.contains(p.id))
            .toList()
          ..sort((a, b) => b.id.compareTo(a.id)));

/// Feed do fórum: mais novo primeiro, filtrado por tópico. Alertas da Jacy
/// ainda ativos aparecem na faixa do topo, não duplicados no feed.
List<PostFancafe> filtrarFeed(
  List<PostFancafe> posts,
  Topico? filtro,
  DateTime agora,
) =>
    (posts
            .where((p) =>
                !p.ativoEm(agora) && (filtro == null || p.topico == filtro))
            .toList()
          ..sort((a, b) => b.id.compareTo(a.id)));

String tempoRelativo(DateTime quando, DateTime agora) {
  final d = agora.difference(quando);
  if (d.inMinutes < 1) return 'agora';
  if (d.inMinutes < 60) return 'há ${d.inMinutes} min';
  if (d.inHours < 24) return 'há ${d.inHours} h';
  return 'há ${d.inDays} d';
}
