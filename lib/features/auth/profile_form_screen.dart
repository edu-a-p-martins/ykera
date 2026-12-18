import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, PostgrestException;
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ykera_widgets.dart';
import '../home/home_screen.dart';
import 'auth_repository.dart';
import 'welcome_screen.dart' show ykeraRoute;

/// Etapa 2 do cadastro: formulário de perfil (triagem e match de mentoria).
class ProfileFormScreen extends StatefulWidget {
  const ProfileFormScreen({
    super.key,
    required this.nome,
    required this.email,
    required this.senha,
  });
  final String nome, email, senha;

  @override
  State<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends State<ProfileFormScreen> {
  final _form = GlobalKey<FormState>();
  final _curso = TextEditingController();
  final _telefone = TextEditingController();
  final AuthRepository _repo = SupabaseAuthRepository();
  int _periodo = 1;
  bool _cotista = false,
      _comunidade = false,
      _trabalho = false,
      _maternidade = false,
      _carregando = false;

  Papel get _papel => papelPorPeriodo(_periodo);

  @override
  void dispose() {
    _curso.dispose();
    _telefone.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _carregando = true);
    try {
      await _repo.registar(RegistoDados(
        nome: widget.nome,
        email: widget.email,
        password: widget.senha,
        curso: _curso.text.trim(),
        periodo: _periodo,
        cotista: _cotista,
        moradoraComunidade: _comunidade,
        experienciaLaboral: _trabalho,
        maternidade: _maternidade,
        telefone: _telefone.text.trim(),
      ));
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
          context, ykeraRoute(const HomeScreen()), (_) => false);
    } on AuthException catch (e) {
      _aviso(e.message);
    } on PostgrestException catch (e) {
      _aviso('Erro ao salvar o perfil: ${e.message}');
    } catch (_) {
      _aviso('Não foi possível concluir o cadastro. Verifique sua conexão.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _aviso(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GradientAppBar(title: 'Seu perfil'),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(
                    child: Text('Etapa 2 de 2 · Conte um pouco sobre você',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _curso,
                    decoration: const InputDecoration(labelText: 'Curso'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Campo obrigatório'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _telefone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                        labelText: 'Telefone',
                        helperText:
                            'Fica oculto até a conversa chegar a 25 mensagens'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Campo obrigatório'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  Text('Período: $_periodo',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Slider(
                    value: _periodo.toDouble(),
                    min: 1,
                    max: 12,
                    divisions: 11,
                    activeColor: AppColors.purple,
                    label: '$_periodo',
                    onChanged: (v) => setState(() => _periodo = v.round()),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Chip(
                      key: ValueKey(_papel),
                      avatar: const Icon(Icons.nights_stay,
                          size: 16, color: Colors.white),
                      backgroundColor: _papel == Papel.caloura
                          ? AppColors.pink
                          : AppColors.purple,
                      label: Text(
                          _papel == Papel.caloura ? 'Caloura' : 'Veterana',
                          style: const TextStyle(color: Colors.white)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Experiências (para o match de mentoria)',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  _sw('Cotista', _cotista, (v) => _cotista = v),
                  _sw('Moradora de comunidade', _comunidade,
                      (v) => _comunidade = v),
                  _sw('Experiência de trabalho', _trabalho,
                      (v) => _trabalho = v),
                  _sw('Maternidade', _maternidade, (v) => _maternidade = v),
                  const SizedBox(height: 20),
                  GradientButton(
                      label: _carregando ? 'Criando…' : 'Concluir cadastro',
                      onPressed: _carregando ? null : _enviar),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sw(String label, bool value, void Function(bool) set) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: AppColors.purple,
        title: Text(label),
        value: value,
        onChanged: (v) => setState(() => set(v)),
      );
}
