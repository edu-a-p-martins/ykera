import 'package:flutter/material.dart';
import '../../core/widgets/ykera_widgets.dart';
import 'profile_form_screen.dart';
import 'welcome_screen.dart' show ykeraRoute;

/// Etapa 1 do cadastro: apenas os dados básicos de acesso.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _email = TextEditingController();
  final _senha = TextEditingController();

  @override
  void dispose() {
    _nome.dispose();
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  void _continuar() {
    if (!_form.currentState!.validate()) return;
    Navigator.push(
      context,
      ykeraRoute(ProfileFormScreen(
        nome: _nome.text.trim(),
        email: _email.text.trim(),
        senha: _senha.text,
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GradientAppBar(title: 'Criar conta'),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _form,
              child: Column(
                children: [
                  const JacyAvatar(size: 80),
                  const SizedBox(height: 12),
                  const Text('Etapa 1 de 2 · Dados básicos',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _nome,
                    decoration: const InputDecoration(labelText: 'Nome'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Campo obrigatório'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'E-mail'),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'E-mail inválido'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _senha,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Senha'),
                    validator: (v) => (v == null || v.length < 6)
                        ? 'Mínimo de 6 caracteres'
                        : null,
                  ),
                  const SizedBox(height: 28),
                  GradientButton(label: 'Continuar', onPressed: _continuar),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
