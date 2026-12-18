import '../auth/auth_repository.dart' show Papel;

/// Patamar de mensagens para revelar o telefone.
const int patamarTelefone = 25;

/// Tamanho máximo de um anexo (igual ao limite do bucket no Supabase).
const int limiteAnexoBytes = 10 * 1024 * 1024;

enum TipoMensagem { texto, imagem, audio, arquivo }

TipoMensagem tipoPorNome(String? nome) => TipoMensagem.values.firstWhere(
      (t) => t.name == nome,
      orElse: () => TipoMensagem.texto,
    );

class Mensagem {
  const Mensagem({
    required this.autoraPapel,
    required this.texto,
    this.tipo = TipoMensagem.texto,
    this.anexoPath,
    this.anexoNome,
    this.anexoBytes,
    this.duracaoMs,
  });
  final Papel autoraPapel;
  final String texto;
  final TipoMensagem tipo;
  final String? anexoPath, anexoNome;
  final int? anexoBytes, duracaoMs;
}

/// Regra de negócio: a caloura NUNCA toma a iniciativa.
/// Ela só pode escrever depois que a veterana enviar a primeira mensagem
/// (texto ou anexo).
bool podeEscrever(Papel papel, List<Mensagem> mensagens) {
  if (papel == Papel.veterana) return true;
  return mensagens.any((m) => m.autoraPapel == Papel.veterana);
}

/// O telefone só é revelado ao atingir o patamar de mensagens.
bool telefoneRevelado(List<Mensagem> mensagens) =>
    mensagens.length >= patamarTelefone;

/// Anexo cabe no limite de 10 MB?
bool anexoDentroDoLimite(int bytes) => bytes > 0 && bytes <= limiteAnexoBytes;
