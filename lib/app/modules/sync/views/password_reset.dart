import 'package:calendario2/app/components/calendar_page.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../config/supabase_config.dart';

const recoveryAddress = 'https://sandamil.github.io/Calendario/?recuperar=1';
const newPasswordMinimum = 8;

String? passwordProblem(String first, String second) {
  if (first.length < newPasswordMinimum) return 'Usa al menos 8 caracteres.';
  if (first != second) return 'Las contraseñas no coinciden.';
  return null;
}

String passwordUpdateError(Object error) {
  if (error is AuthException && error.code == 'same_password') {
    return 'Esa es tu contraseña actual. Elige una diferente y repítela en el segundo campo.';
  }
  return 'No se pudo guardar. Comprueba la contraseña o solicita otro enlace.';
}

class PasswordReset extends StatefulWidget {
  const PasswordReset({super.key});
  @override
  State<PasswordReset> createState() => _PasswordResetState();
}

class _PasswordResetState extends State<PasswordReset> {
  final client = SupabaseClient(
    SupabaseConfig.url,
    SupabaseConfig.publishableKey,
    authOptions: AuthClientOptions(
      autoRefreshToken: false,
      pkceAsyncStorage: SharedPreferencesGotrueAsyncStorage(),
    ),
  );
  final first = TextEditingController(), second = TextEditingController();
  bool busy = false, verified = false, done = false;
  String message = '';
  @override
  void initState() {
    super.initState();
    final code = Uri.base.queryParameters['code'];
    if (code != null) {
      busy = true;
      verify(code);
    } else if (Uri.base.queryParameters.containsKey('error') ||
        Uri.base.fragment.contains('error=')) {
      message = 'El enlace ha caducado. Solicita otro.';
    }
  }

  Future<void> verify(String code) async {
    try {
      final result = await client.auth.exchangeCodeForSession(code);
      verified = result.redirectType == AuthChangeEvent.passwordRecovery.name;
    } catch (_) {
      verified = false;
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      if (!verified) {
        message =
            'Enlace no válido. Solicita otro y ábrelo en este mismo navegador.';
      }
    });
  }

  Future<void> submit() async {
    if (busy || done) return;
    final problem = verified
        ? passwordProblem(first.text, second.text)
        : (!first.text.trim().contains('@') ? 'Introduce tu correo.' : null);
    if (problem != null) {
      setState(() => message = problem);
      return;
    }
    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (verified) {
        await client.auth.updateUser(UserAttributes(password: first.text));
        done = true;
        message =
            'Contraseña actualizada. Vuelve a Calendario e inicia sesión.';
        try {
          await client.auth.signOut(scope: SignOutScope.local);
        } catch (_) {}
      } else {
        await client.auth.resetPasswordForEmail(
          first.text.trim(),
          redirectTo: recoveryAddress,
        );
        message = 'Si la cuenta existe, recibirás un enlace. Ábrelo en este mismo navegador.';
      }
      if (mounted) {
        first.clear();
        second.clear();
      }
    } catch (error) {
      message = verified ? passwordUpdateError(error) : 'No se pudo enviar el correo. Espera unos minutos e inténtalo de nuevo.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    first.dispose();
    second.dispose();
    client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CalendarPage(
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: CalendarCard(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Center(child: CalendarMark(Icons.lock_reset)),
                      const SizedBox(height: 16),
                      Text(
                        'Calendario',
                        textAlign: TextAlign.center,
                        style: CalendarSurfaces.title(
                          Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        done
                            ? 'Contraseña guardada'
                            : verified
                            ? 'Elige una contraseña nueva'
                            : 'Recupera tu contraseña',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 20),
                      if (!done && !busy) ...[
                        TextField(
                          controller: first,
                          obscureText: verified,
                          autocorrect: false,
                          enableSuggestions: false,
                          keyboardType: verified
                              ? TextInputType.visiblePassword
                              : TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: verified
                                ? 'Nueva contraseña (mínimo 8)'
                                : 'Correo electrónico',
                          ),
                        ),
                        if (verified)
                          TextField(
                            controller: second,
                            obscureText: true,
                            autocorrect: false,
                            enableSuggestions: false,
                            decoration: const InputDecoration(
                              labelText: 'Repite la contraseña',
                            ),
                          ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: submit,
                          child: Text(
                            verified ? 'Guardar contraseña' : 'Enviar enlace',
                          ),
                        ),
                      ],
                      if (busy) const LinearProgressIndicator(),
                      if (message.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(message),
                        ),
                      if (!busy)
                        TextButton(
                          onPressed: () => launchUrl(
                            Uri.parse('https://sandamil.github.io/Calendario/'),
                            webOnlyWindowName: '_self',
                          ),
                          child: const Text('Volver a Calendario'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
