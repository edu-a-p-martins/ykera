import 'package:supabase_flutter/supabase_flutter.dart';

/// Papel da utilizadora, definido pela triagem de registo.
enum Papel { caloura, veterana }

/// Caloura: até ao 4º período. Veterana: acima disso.
Papel papelPorPeriodo(int periodo) =>
    periodo <= 4 ? Papel.caloura : Papel.veterana;

class RegistoDados {
  RegistoDados({
    required this.nome,
    required this.email,
    required this.password,
    required this.curso,
    required this.periodo,
    this.cotista = false,
    this.moradoraComunidade = false,
    this.experienciaLaboral = false,
    this.maternidade = false,
    this.telefone = '',
  });
  final String nome, email, password, curso, telefone;
  final int periodo;
  final bool cotista, moradoraComunidade, experienciaLaboral, maternidade;
  Papel get papel => papelPorPeriodo(periodo);
}

abstract class AuthRepository {
  Future<void> login(String email, String password);
  Future<void> registar(RegistoDados dados);
}

/// Implementação mock (útil para testes sem rede).
class MockAuthRepository implements AuthRepository {
  @override
  Future<void> login(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 600));
  }

  @override
  Future<void> registar(RegistoDados dados) async {
    await Future.delayed(const Duration(milliseconds: 800));
  }
}

/// Implementação real com Supabase Auth + tabelas profiles/private_contacts.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseClient get _db => Supabase.instance.client;

  @override
  Future<void> login(String email, String password) async {
    await _db.auth.signInWithPassword(email: email, password: password);
  }

  @override
  Future<void> registar(RegistoDados dados) async {
    final res = await _db.auth.signUp(
      email: dados.email,
      password: dados.password,
      data: {'nome': dados.nome},
    );
    final user = res.user;
    if (user == null || res.session == null) {
      // Com "Confirm email" ativo no Supabase não há sessão ainda,
      // então o RLS impediria a gravação do perfil.
      throw const AuthException(
          'Confirme seu e-mail pelo link enviado e depois faça login.');
    }
    await _db.from('profiles').insert({
      'id': user.id,
      'nome': dados.nome,
      'curso': dados.curso,
      'periodo': dados.periodo,
      'cotista': dados.cotista,
      'moradora_comunidade': dados.moradoraComunidade,
      'experiencia_laboral': dados.experienciaLaboral,
      'maternidade': dados.maternidade,
    });
    await _db.from('private_contacts').insert({
      'user_id': user.id,
      'telefone': dados.telefone,
    });
  }
}
