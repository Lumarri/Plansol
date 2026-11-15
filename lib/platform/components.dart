import 'package:flutter/material.dart';

import '../theme.dart';
import 'api.dart';

Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

void notice(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String action = 'Confirmar',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

class ContentPage extends StatelessWidget {
  const ContentPage({
    super.key,
    required this.title,
    required this.children,
    this.actions,
    this.bottom,
  });
  final String title;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? bottom;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), actions: actions),
    body: Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (bottom != null) ActionFooter(child: bottom!),
      ],
    ),
  );
}

class ActionFooter extends StatelessWidget {
  const ActionFooter({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Palette.white,
      border: Border(top: BorderSide(color: Palette.line)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    ),
  );
}

class ActionButton extends StatefulWidget {
  const ActionButton({
    super.key,
    required this.label,
    required this.run,
    this.secondary = false,
  });
  final String label;
  final Future<void> Function() run;
  final bool secondary;
  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool busy = false;
  Future<void> run() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.run();
    } catch (e) {
      if (mounted) notice(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => widget.secondary
      ? OutlinedButton(
          onPressed: busy ? null : run,
          child: Text(busy ? 'Un momento…' : widget.label),
        )
      : FilledButton(
          onPressed: busy ? null : run,
          child: Text(busy ? 'Guardando…' : widget.label),
        );
}

class RemotePage extends StatefulWidget {
  const RemotePage({
    super.key,
    required this.title,
    required this.load,
    required this.builder,
  });
  final String title;
  final Future<Json> Function() load;
  final Widget Function(BuildContext, Json, VoidCallback) builder;
  @override
  State<RemotePage> createState() => _RemotePageState();
}

class _RemotePageState extends State<RemotePage> {
  late Future<Json> result = widget.load();
  void reload() => setState(() => result = widget.load());
  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: result,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return Scaffold(
          appBar: AppBar(title: Text(widget.title)),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      if (snapshot.hasError) {
        return ContentPage(
          title: widget.title,
          children: [FailureView(message: '${snapshot.error}', retry: reload)],
        );
      }
      return widget.builder(context, snapshot.data!, reload);
    },
  );
}

class FailureView extends StatelessWidget {
  const FailureView({super.key, required this.message, required this.retry});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: [
        const Icon(Icons.cloud_off_outlined, size: 30),
        const SizedBox(height: 12),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: retry, child: const Text('Reintentar')),
      ],
    ),
  );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.title, {super.key, this.detail});
  final String title;
  final String? detail;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        if (detail != null) ...[
          const SizedBox(height: 5),
          Text(detail!, style: const TextStyle(color: Palette.muted)),
        ],
      ],
    ),
  );
}

class ChoiceField extends StatelessWidget {
  const ChoiceField({
    super.key,
    required this.label,
    required this.value,
    required this.choices,
    required this.onChanged,
    this.optional = false,
  });
  final String label;
  final String? value;
  final Map<String, String> choices;
  final ValueChanged<String?> onChanged;
  final bool optional;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: DropdownButtonFormField<String>(
      key: ValueKey('$label:$value'),
      initialValue: choices.containsKey(value) ? value : null,
      isExpanded: true,
      menuMaxHeight: 360,
      decoration: InputDecoration(labelText: label),
      items: [
        if (optional)
          const DropdownMenuItem(value: '', child: Text('Cualquiera')),
        ...choices.entries.map(
          (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
        ),
      ],
      onChanged: onChanged,
    ),
  );
}

class EntryField extends StatelessWidget {
  const EntryField({
    super.key,
    required this.label,
    required this.controller,
    this.lines = 1,
    this.limit = 3000,
    this.required = false,
    this.keyboard,
    this.error,
    this.obscure = false,
  });
  final String label;
  final TextEditingController controller;
  final int lines, limit;
  final bool required, obscure;
  final TextInputType? keyboard;
  final String? error;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      minLines: lines,
      maxLines: obscure
          ? 1
          : lines == 1
          ? 1
          : lines + 3,
      maxLength: limit,
      obscureText: obscure,
      keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label,
        alignLabelWithHint: lines > 1,
        errorText: error,
        counterText: '',
      ),
      validator: required
          ? (v) => (v ?? '').trim().isEmpty ? 'Completa este campo.' : null
          : null,
    ),
  );
}

class VacancyRow extends StatelessWidget {
  const VacancyRow({
    super.key,
    required this.job,
    required this.onOpen,
    this.onSave,
  });
  final Json job;
  final VoidCallback onOpen;
  final Future<void> Function()? onSave;
  @override
  Widget build(BuildContext context) => Material(
    color: Palette.white,
    child: InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${job['title']}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (onSave != null)
                  IconButton(
                    tooltip: job['saved'] == true
                        ? 'Quitar de guardados'
                        : 'Guardar empleo',
                    onPressed: () async {
                      try {
                        await onSave!();
                      } catch (e) {
                        if (context.mounted) notice(context, '$e');
                      }
                    },
                    icon: Icon(
                      job['saved'] == true
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color: job['saved'] == true
                          ? Palette.clay
                          : Palette.muted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${job['company']}',
              style: const TextStyle(color: Palette.muted),
            ),
            const SizedBox(height: 12),
            Text(
              salary(job),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text('${job['district']} · ${employmentModes[job['mode']] ?? ''}'),
            const SizedBox(height: 5),
            Text(
              '${employmentTypes[job['type']] ?? ''} · ${employmentLevels[job['level']] ?? ''}',
              style: const TextStyle(color: Palette.muted),
            ),
            if (job['schedule'] != null && '${job['schedule']}'.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                '${job['schedule']}',
                style: const TextStyle(color: Palette.muted),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'Publicado ${limaDate(job['created'])}',
              style: const TextStyle(fontSize: 12, color: Palette.muted),
            ),
            if (job['application'] != null)
              Text(
                'Tu postulación: ${stateLabel(job['application']['state'])}',
                style: const TextStyle(
                  color: Palette.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (job['draft'] == true)
              const Text(
                'Tienes un borrador para retomar',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
          ],
        ),
      ),
    ),
  );
}
