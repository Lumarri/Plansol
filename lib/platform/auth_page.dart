import 'package:flutter/material.dart';

import 'api.dart';
import 'components.dart';

Future<bool> requireSession(BuildContext context, EmploymentModel model) async {
  if (model.signedIn) return true;
  return await openPage<bool>(context, AccessPage(model: model)) == true;
}

class AccessPage extends StatefulWidget {
  const AccessPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  State<AccessPage> createState() => _AccessPageState();
}

class _AccessPageState extends State<AccessPage> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController(),
      code = TextEditingController();
  String mode = 'login';
  String? error, information;
  bool busy = false;
  @override
  void dispose() {
    for (final c in [email, password, name, code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (mode == 'login') {
        await widget.model.login(email.text.trim(), password.text);
        if (mounted) Navigator.pop(context, true);
      } else {
        final result = await widget.model.api.post('auth/$mode', {
          'email': email.text.trim(),
          'password': password.text,
          'name': name.text,
          'code': code.text.trim(),
        });
        if (mounted) {
          setState(() {
            information = '${result['message']}';
            mode = switch (mode) {
              'register' || 'resend' => 'verify',
              'recover' => 'reset',
              _ => 'login',
            };
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: switch (mode) {
      'register' => 'Crea tu cuenta',
      'recover' || 'reset' => 'Recuperar acceso',
      'verify' => 'Verificar correo',
      _ => 'Entrar a Plansol',
    },
    children: [
      const Text(
        'Encuentra trabajo en Lima',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      const Text(
        'Puedes estudiar, empezar sin experiencia o buscar tu siguiente empleo. Tu perfil se completa a tu ritmo.',
      ),
      const SizedBox(height: 24),
      if (information != null) ...[
        Text(information!),
        const SizedBox(height: 16),
      ],
      if (error != null) ...[
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        const SizedBox(height: 16),
      ],
      Form(
        key: form,
        child: Column(
          children: [
            if (mode == 'register')
              EntryField(
                label: 'Tu nombre',
                controller: name,
                required: true,
                limit: 100,
              ),
            EntryField(
              label: 'Correo de acceso',
              controller: email,
              keyboard: TextInputType.emailAddress,
              required: true,
              limit: 254,
            ),
            if (['login', 'register', 'reset'].contains(mode))
              EntryField(
                label: mode == 'login'
                    ? 'Contraseña'
                    : 'Contraseña (mínimo 10 caracteres)',
                controller: password,
                obscure: true,
                required: true,
                limit: 128,
              ),
            if (['verify', 'reset'].contains(mode))
              EntryField(
                label: 'Código de verificación',
                controller: code,
                required: true,
                limit: 200,
              ),
          ],
        ),
      ),
      FilledButton(
        onPressed: busy ? null : submit,
        child: Text(
          busy
              ? 'Un momento…'
              : switch (mode) {
                  'register' => 'Crear cuenta',
                  'recover' => 'Solicitar recuperación',
                  'verify' => 'Verificar correo',
                  'reset' => 'Guardar contraseña',
                  _ => 'Entrar',
                },
        ),
      ),
      if (mode == 'login') ...[
        TextButton(
          onPressed: () => setState(() {
            mode = 'register';
            error = null;
          }),
          child: const Text('Crear una cuenta'),
        ),
        TextButton(
          onPressed: () => setState(() {
            mode = 'recover';
            error = null;
          }),
          child: const Text('Olvidé mi contraseña'),
        ),
        TextButton(
          onPressed: () => setState(() {
            mode = 'verify';
            error = null;
          }),
          child: const Text('Ya tengo un código de verificación'),
        ),
        const SectionLabel(
          'Probar los roles',
          detail: 'Entorno de desarrollo · cuentas y empleadores ficticios.',
        ),
        ...const {
          'estudiante': 'Estudiante',
          'trabajador': 'Persona que busca trabajo',
          'empleador': 'Empleador',
          'reclutador': 'Reclutador',
          'moderador': 'Moderación',
        }.entries.map(
          (e) => TextButton(
            onPressed: busy
                ? null
                : () {
                    email.text = '${e.key}@plansol.test';
                    password.text = 'LimaDemo2026!';
                    submit();
                  },
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Entrar como ${e.value.toLowerCase()}'),
            ),
          ),
        ),
      ] else
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() {
                  mode = 'login';
                  error = null;
                }),
          child: const Text('Volver al inicio de sesión'),
        ),
    ],
  );
}
