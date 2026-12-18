import 'package:supabase_flutter/supabase_flutter.dart';

/// Repositório dedicado à comunicação com a agente assistiva Jacy (IA).
class JacyRepository {
  SupabaseClient get _db => Supabase.instance.client;

  /// Envia uma mensagem de texto para a Edge Function e retorna a resposta da IA.
  Future<String> falarComJacy(String textoUser) async {
    try {
      final response = await _db.functions.invoke(
        'jacy-chat',
        body: {'mensagem': textoUser},
      );

      // Verifica se a resposta foi bem-sucedida e contém dados
      if (response.status == 200 && response.data != null) {
        return response.data['resposta'] as String;
      } else {
        return 'Desculpa, mona, ocorreu um erro ao processar a sua mensagem.';
      }
    } on FunctionException catch (e) {
      // Erros retornados diretamente pela Edge Function (ex: 500)
      return 'Ocorreu um erro no servidor da Jacy: ${e.reasonPhrase}';
    } catch (e) {
      // Erros de rede ou tempo limite
      return 'Não foi possível contactar a Jacy. Verifique sua conexão à internet.';
    }
  }
}