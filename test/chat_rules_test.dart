import 'package:flutter_test/flutter_test.dart';
import 'package:ykera/features/auth/auth_repository.dart';
import 'package:ykera/features/chat/chat_rules.dart';
import 'package:ykera/features/chat/anexo_utils.dart';

void main() {
  const daVeterana = Mensagem(autoraPapel: Papel.veterana, texto: 'Oi!');

  test('caloura não pode escrever antes da veterana', () {
    expect(podeEscrever(Papel.caloura, []), isFalse);
  });

  test('caloura pode escrever depois da primeira mensagem da veterana', () {
    expect(podeEscrever(Papel.caloura, [daVeterana]), isTrue);
  });

  test('veterana sempre pode escrever', () {
    expect(podeEscrever(Papel.veterana, []), isTrue);
  });

  test('telefone só é revelado no patamar de 25 mensagens', () {
    final poucas = List.filled(24, daVeterana);
    final todas = List.filled(25, daVeterana);
    expect(telefoneRevelado(poucas), isFalse);
    expect(telefoneRevelado(todas), isTrue);
  });

  test('triagem: até o 4º período é caloura', () {
    expect(papelPorPeriodo(4), Papel.caloura);
    expect(papelPorPeriodo(5), Papel.veterana);
  });

  test('anexo da veterana libera a caloura para escrever', () {
    const audio = Mensagem(
      autoraPapel: Papel.veterana,
      texto: '',
      tipo: TipoMensagem.audio,
      anexoPath: 'c/a.m4a',
    );
    expect(podeEscrever(Papel.caloura, [audio]), isTrue);
  });

  test('limite de anexo: até 10 MB', () {
    expect(anexoDentroDoLimite(10 * 1024 * 1024), isTrue);
    expect(anexoDentroDoLimite(10 * 1024 * 1024 + 1), isFalse);
    expect(anexoDentroDoLimite(0), isFalse);
  });

  test('tipoPorNome converte e usa texto como padrão', () {
    expect(tipoPorNome('imagem'), TipoMensagem.imagem);
    expect(tipoPorNome(null), TipoMensagem.texto);
    expect(tipoPorNome('xyz'), TipoMensagem.texto);
  });

  test('nomeSeguro e nomeJpg', () {
    expect(nomeSeguro('minha foto (1).png'), 'minha_foto__1_.png');
    expect(nomeJpg('foto.png'), 'foto.jpg');
  });
}
