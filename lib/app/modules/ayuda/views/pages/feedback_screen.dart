import 'package:calendario2/app/components/calendar_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});
  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const email = 'ajatsoft@gmail.com';
  final text = TextEditingController();
  int? rating;
  String? status;
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  String get body => [
    if (rating != null) 'Valoración: $rating/5',
    text.text.trim(),
  ].join('\n\n');
  Future<void> prepare() async {
    final uri = Uri(
      scheme: 'mailto',
      path: email,
      query: 'subject=Calendario&body=${Uri.encodeComponent(body)}',
    );
    try {
      if (await launchUrl(uri)) return;
    } catch (_) {}
    if (mounted) {
      setState(
        () => status =
            'No se pudo abrir el correo. Copia el comentario y envíalo a $email.',
      );
    }
  }

  Future<void> copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: body));
      if (mounted) setState(() => status = 'Comentario copiado.');
    } catch (_) {
      if (mounted) {
        setState(
          () => status = 'Selecciona el texto para copiarlo manualmente.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = text.text.trim().isNotEmpty;
    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          leading: const CloseButton(),
          title: const Text('Comentarios'),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              CalendarCard(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Valora tu experiencia'),
                      Wrap(
                        children: [
                          for (var i = 1; i <= 5; i++)
                            IconButton(
                              tooltip: '$i de 5',
                              isSelected: i <= (rating ?? 0),
                              onPressed: () => setState(
                                () => rating = rating == i ? null : i,
                              ),
                              icon: const Icon(Icons.star_border),
                              selectedIcon: const Icon(Icons.star_rounded),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: text,
                        minLines: 3,
                        maxLines: 8,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: '¿Qué mejorarías?',
                        ),
                        onChanged: (_) => setState(() => status = null),
                      ),
                    ],
                  ),
                ),
              ),
              const SelectableText(
                'Revisa el mensaje y envíalo desde tu aplicación de correo a $email.',
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: ready ? prepare : null,
                icon: const Icon(Icons.mail_outline),
                label: const Text('Preparar correo'),
              ),
              TextButton(
                onPressed: ready ? copy : null,
                child: const Text('Copiar comentario'),
              ),
              if (status != null)
                Semantics(liveRegion: true, child: Text(status!)),
            ],
          ),
        ),
      ),
    );
  }
}
