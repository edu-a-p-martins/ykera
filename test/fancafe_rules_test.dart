import 'package:flutter_test/flutter_test.dart';
import 'package:ykera/features/fancafe/fancafe_rules.dart';

PostFancafe post(
  int id, {
  Topico topico = Topico.eventos,
  bool jacy = false,
  DateTime? fixadoAte,
}) =>
    PostFancafe(
      id: id,
      autorId: jacy ? null : 'u$id',
      autorNome: jacy ? 'Jacy' : 'Ana',
      topico: topico,
      corpo: 'texto $id',
      criadoEm: DateTime(2026, 10, 27, 12),
      jacy: jacy,
      fixadoAte: fixadoAte,
    );

void main() {
  final agora = DateTime(2026, 10, 27, 12, 30);
  final futuro = agora.add(const Duration(hours: 2));
  final passado = agora.subtract(const Duration(minutes: 1));

  test('alertasAtivos: só da Jacy, dentro do prazo e não dispensados', () {
    final posts = [
      post(1, jacy: true, fixadoAte: futuro),
      post(2, jacy: true, fixadoAte: passado),
      post(3, jacy: true, fixadoAte: futuro),
      post(4),
    ];
    final r = alertasAtivos(posts, {3}, agora);
    expect(r.map((p) => p.id), [1]);
  });

  test('filtrarFeed: filtra por tópico, mais novo primeiro, sem alerta ativo', () {
    final posts = [
      post(1, topico: Topico.duvidas),
      post(2, topico: Topico.eventos),
      post(3, topico: Topico.duvidas),
      post(4, topico: Topico.alertas, jacy: true, fixadoAte: futuro),
    ];
    expect(filtrarFeed(posts, null, agora).map((p) => p.id), [3, 2, 1]);
    expect(
        filtrarFeed(posts, Topico.duvidas, agora).map((p) => p.id), [3, 1]);
  });

  test('alerta da Jacy expirado volta para o feed', () {
    final posts = [post(1, topico: Topico.alertas, jacy: true, fixadoAte: passado)];
    expect(filtrarFeed(posts, null, agora).map((p) => p.id), [1]);
  });

  test('tempoRelativo', () {
    expect(tempoRelativo(agora, agora), 'agora');
    expect(tempoRelativo(agora.subtract(const Duration(minutes: 5)), agora),
        'há 5 min');
    expect(tempoRelativo(agora.subtract(const Duration(hours: 3)), agora),
        'há 3 h');
    expect(tempoRelativo(agora.subtract(const Duration(days: 2)), agora),
        'há 2 d');
  });

  test('fromMap: Jacy usa o nome Jacy e lê localidade e fixação', () {
    final p = PostFancafe.fromMap(
      {
        'id': 9,
        'autor_id': null,
        'topico': 'alertas',
        'corpo': 'x',
        'created_at': '2026-10-27T12:00:00Z',
        'localidade_id': 2,
        'risco': false,
        'jacy': true,
        'fixado_ate': '2026-10-27T15:00:00Z',
      },
      nomeDe: (_) => 'Ana',
      localidadeDe: (id) => id == 2 ? 'Fundão' : null,
    );
    expect(p.autorNome, 'Jacy');
    expect(p.localidadeNome, 'Fundão');
    expect(p.topico, Topico.alertas);
    expect(p.fixadoAte, isNotNull);
  });
}
