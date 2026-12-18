/// Configuração do Supabase. Só a chave PÚBLICA (publishable) pode estar aqui.
/// Nunca coloque a chave `sb_secret_` em código de app.
/// Pode ser sobrescrita com --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...
class SupabaseConfig {
  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://pwvoonqfiqovkqcntmeq.supabase.co',
  );
  static const publishableKey = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue: 'sb_publishable_K8YWe5UzxcO4OAaDjTetIA_RZ7ugiue',
  );
}
