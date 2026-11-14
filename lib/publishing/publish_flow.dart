import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../location/location_fields.dart';
import '../store.dart';
import '../theme.dart';
import '../validators.dart';
import '../widgets.dart';
import 'publish_draft.dart';

/// A full-screen flow with its own Android-compatible navigation stack.
class PublishFlow extends StatefulWidget {
  const PublishFlow({super.key, required this.store});
  final PlansolStore store;

  @override
  State<PublishFlow> createState() => _PublishFlowState();
}

class _PublishFlowState extends State<PublishFlow> {
  static const routes = ['category', 'details', 'place', 'budget', 'review'];
  final navigator = GlobalKey<NavigatorState>();
  late final draft = PublishDraft(initialLocation: widget.store.location);
  bool submitted = false;

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  void back() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (navigator.currentState!.canPop()) {
      navigator.currentState!.pop();
    } else {
      Navigator.of(context).pop(false);
    }
  }

  void close() => Navigator.of(context).pop(false);

  void next(int step, bool editing) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (editing) {
      navigator.currentState!.pop();
    } else {
      navigator.currentState!.pushNamed(routes[step + 1]);
    }
  }

  void edit(int step) => navigator.currentState!.push<void>(
    MaterialPageRoute<void>(
      settings: RouteSettings(name: 'edit-${routes[step]}'),
      builder: (_) => screen(step, editing: true),
    ),
  );

  void publish() {
    if (submitted) return;
    final invalidStep = draft.firstInvalidStep;
    if (invalidStep != null) {
      edit(invalidStep);
      return;
    }
    submitted = true;
    widget.store.publish(draft.toJob(initials: widget.store.profile.initials));
    Navigator.of(context).pop(true);
  }

  Widget screen(int step, {bool editing = false}) => _PublishStepPage(
    step: step,
    draft: draft,
    editing: editing,
    onBack: back,
    onClose: close,
    onNext: () => next(step, editing),
    onEdit: edit,
    onPublish: publish,
  );

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<bool>(
    onPopWithResult: (_) => back(),
    child: Navigator(
      key: navigator,
      initialRoute: routes.first,
      onGenerateRoute: (settings) {
        final step = routes.indexOf(settings.name ?? '');
        if (step < 0) {
          throw StateError('Unknown publishing step: ${settings.name}');
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => screen(step),
        );
      },
    ),
  );
}

class _PublishStepPage extends StatefulWidget {
  const _PublishStepPage({
    required this.step,
    required this.draft,
    required this.editing,
    required this.onBack,
    required this.onClose,
    required this.onNext,
    required this.onEdit,
    required this.onPublish,
  });
  final int step;
  final PublishDraft draft;
  final bool editing;
  final VoidCallback onBack, onClose, onNext, onPublish;
  final ValueChanged<int> onEdit;

  @override
  State<_PublishStepPage> createState() => _PublishStepPageState();
}

class _PublishStepPageState extends State<_PublishStepPage> {
  static const labels = [
    'Categoría',
    'Descripción',
    'Lugar y fecha',
    'Presupuesto',
    'Revisión',
  ];
  final form = GlobalKey<FormState>();
  final scroll = ScrollController();
  bool showCategoryError = false;

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void continueStep() {
    if (widget.step == 0 && widget.draft.category == null) {
      setState(() => showCategoryError = true);
      return;
    }
    if (!form.currentState!.validate()) return;
    widget.onNext();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: ValueKey(
      'publish-step-${widget.step}${widget.editing ? '-edit' : ''}',
    ),
    appBar: AppBar(
      backgroundColor: Palette.paper,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        key: const Key('publish-back'),
        onPressed: widget.onBack,
        tooltip: 'Volver',
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      title: const Text(
        'Necesito una mano',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      actions: [
        IconButton(
          onPressed: widget.onClose,
          tooltip: 'Salir de la publicación',
          icon: const Icon(Icons.close_rounded),
        ),
        const SizedBox(width: 4),
      ],
    ),
    body: Column(
      children: [
        Expanded(
          child: SafeArea(
            top: false,
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Form(
                  key: form,
                  child: SingleChildScrollView(
                    controller: scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
                    child: ListenableBuilder(
                      listenable: widget.draft,
                      builder: (context, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StepProgress(
                            step: widget.step,
                            label: labels[widget.step],
                          ),
                          const SizedBox(height: 28),
                          switch (widget.step) {
                            0 => _CategorySection(
                              draft: widget.draft,
                              showError: showCategoryError,
                            ),
                            1 => _DescriptionSection(draft: widget.draft),
                            2 => _PlaceSection(draft: widget.draft),
                            3 => _BudgetSection(draft: widget.draft),
                            _ => _ReviewSection(
                              draft: widget.draft,
                              onEdit: widget.onEdit,
                            ),
                          },
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            color: Palette.white,
            border: Border(top: BorderSide(color: Palette.line)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                14,
                24,
                MediaQuery.viewInsetsOf(context).bottom > 0 ? 10 : 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 552),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: Key(
                          widget.step == 4 ? 'publish-submit' : 'publish-next',
                        ),
                        onPressed: widget.step == 4
                            ? widget.onPublish
                            : continueStep,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              widget.step == 4
                                  ? 'Publicar mi trabajo'
                                  : widget.editing
                                  ? 'Guardar cambios'
                                  : 'Continuar',
                            ),
                            const SizedBox(width: 10),
                            Icon(
                              widget.step == 4 || widget.editing
                                  ? Icons.check_rounded
                                  : Icons.arrow_forward_rounded,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    widget.step == 4
                        ? 'Publicación de prueba · Solo visible en esta sesión'
                        : 'Paso ${widget.step + 1} de 5 · A tu ritmo, sin complicaciones',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, color: Palette.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.step, required this.label});
  final int step;
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Paso ${step + 1} de 5: $label',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(
            5,
            (index) => Expanded(
              child: Container(
                margin: EdgeInsets.only(right: index == 4 ? 0 : 6),
                height: 4,
                decoration: BoxDecoration(
                  color: index <= step ? Palette.olive : Palette.line,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SmallLabel(label.toUpperCase(), color: Palette.olive),
      ],
    ),
  );
}

class _StepHeading extends StatelessWidget {
  const _StepHeading(this.title, this.description);
  final String title, description;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: editorial(32)),
      const SizedBox(height: 12),
      Text(
        description,
        style: const TextStyle(color: Palette.muted, fontSize: 13, height: 1.7),
      ),
      const SizedBox(height: 26),
    ],
  );
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.draft, required this.showError});
  final PublishDraft draft;
  final bool showError;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _StepHeading(
        '¿En qué necesitas\nuna mano?',
        'Empecemos por el tipo de trabajo. Así será más fácil encontrar las manos indicadas.',
      ),
      LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: 12,
          runSpacing: 12,
          children: Category.values
              .where((category) => category != Category.all)
              .map((category) {
                final selected = draft.category == category;
                return SizedBox(
                  width: (constraints.maxWidth - 12) / 2,
                  child: Semantics(
                    selected: selected,
                    button: true,
                    child: Material(
                      color: selected ? Palette.sage : Palette.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: selected ? Palette.olive : Palette.line,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: Key('publish-category-${category.name}'),
                        onTap: () => draft.selectCategory(category),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    category.icon,
                                    size: 26,
                                    color: selected
                                        ? Palette.olive
                                        : Palette.clay,
                                  ),
                                  const Spacer(),
                                  if (selected)
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: Palette.olive,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                category.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              })
              .toList(),
        ),
      ),
      if (showError && draft.category == null)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Semantics(
            liveRegion: true,
            child: Text(
              'Elige una categoría para continuar.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ),
        ),
      const SizedBox(height: 24),
      const Row(
        children: [
          SunMark(size: 26, color: Palette.olive),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Un primer paso para hacer algo bueno.',
              style: TextStyle(fontSize: 12, color: Palette.muted),
            ),
          ),
        ],
      ),
    ],
  );
}

class _DescriptionSection extends StatelessWidget {
  const _DescriptionSection({required this.draft});
  final PublishDraft draft;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _StepHeading(
        'Cuéntanos la idea.',
        'No hace falta complicarse. Explica qué necesitas con tus propias palabras.',
      ),
      Pill(draft.category!.label, icon: draft.category!.icon),
      const SizedBox(height: 22),
      TextFormField(
        key: const Key('job-title'),
        controller: draft.title,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.next,
        maxLength: 80,
        decoration: const InputDecoration(
          labelText: 'Dale un título a tu trabajo',
          hintText: 'Por ejemplo: instalar unas repisas',
        ),
        validator: validateJobTitle,
      ),
      const SizedBox(height: 18),
      TextFormField(
        key: const Key('job-description'),
        controller: draft.description,
        textCapitalization: TextCapitalization.sentences,
        minLines: 5,
        maxLines: 8,
        maxLength: 1200,
        decoration: const InputDecoration(
          labelText: '¿Qué hay que hacer?',
          alignLabelWithHint: true,
          hintText: 'Cuéntanos los detalles: qué necesitas, cuánto hay que hacer y cómo te gustaría que quede.',
        ),
        validator: validateJobDescription,
      ),
    ],
  );
}

class _PlaceSection extends StatelessWidget {
  const _PlaceSection({required this.draft});
  final PublishDraft draft;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _StepHeading(
        '¿Dónde y para cuándo?',
        'Conecta con personas de tu zona y dales una idea de tu disponibilidad.',
      ),
      LimaLocationFields(
        keyPrefix: 'job',
        zone: draft.zone,
        district: draft.location,
        onZoneChanged: (zone) {
          if (zone != null) draft.selectZone(zone);
        },
        onDistrictChanged: (district) {
          if (district != null) draft.selectLocation(district);
        },
      ),
      const SizedBox(height: 22),
      TextFormField(
        key: const Key('job-address'),
        controller: draft.address,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        minLines: 2,
        maxLines: 3,
        maxLength: 180,
        decoration: const InputDecoration(
          labelText: 'Dirección del trabajo',
          alignLabelWithHint: true,
          hintText: 'Calle, número, interior o referencia para llegar',
          helperText: 'Escríbela tú; se mostrará en los detalles del trabajo.',
          helperMaxLines: 2,
        ),
        validator: validateJobAddress,
      ),
      const SizedBox(height: 22),
      TextFormField(
        key: const Key('job-when'),
        controller: draft.when,
        textCapitalization: TextCapitalization.sentences,
        maxLength: 80,
        decoration: const InputDecoration(
          labelText: 'Fecha o disponibilidad (opcional)',
          hintText: 'Por ejemplo: este sábado por la mañana',
          alignLabelWithHint: true,
        ),
        validator: (value) => (value?.length ?? 0) > 80
            ? 'Usa un máximo de 80 caracteres.'
            : null,
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: ['A coordinar', 'Hoy', 'Mañana', 'Esta semana']
            .map(
              (when) => ChoiceChip(
                label: Text(when, style: const TextStyle(fontSize: 11)),
                selected:
                    draft.when.text == when ||
                    (draft.when.text.isEmpty && when == 'A coordinar'),
                onSelected: (_) => draft.when.text = when,
              ),
            )
            .toList(),
      ),
    ],
  );
}

class _BudgetSection extends StatelessWidget {
  const _BudgetSection({required this.draft});
  final PublishDraft draft;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _StepHeading(
        'Pongámosle un monto.',
        'Un presupuesto aproximado está bien. Podrás conversarlo con quien postule.',
      ),
      TextFormField(
        key: const Key('job-amount'),
        controller: draft.amount,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.next,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        style: editorial(32),
        decoration: const InputDecoration(
          labelText: 'Tu presupuesto en soles',
          prefixText: 'S/ ',
          hintText: '0',
        ),
        validator: validateAmount,
      ),
      const SizedBox(height: 28),
      TextFormField(
        key: const Key('job-materials'),
        controller: draft.materials,
        textCapitalization: TextCapitalization.sentences,
        minLines: 3,
        maxLines: 5,
        maxLength: 200,
        decoration: const InputDecoration(
          labelText: 'Materiales y herramientas (opcional)',
          alignLabelWithHint: true,
          hintText: '¿Tienes los materiales o necesitas que los lleven?',
        ),
        validator: (value) => (value?.length ?? 0) > 200
            ? 'Usa un máximo de 200 caracteres.'
            : null,
      ),
      const SizedBox(height: 22),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Palette.sage,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.handshake_outlined, color: Palette.olive),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Después podrán dejar el monto, los tiempos y el alcance en un acuerdo.',
                style: TextStyle(
                  color: Palette.olive,
                  fontSize: 12,
                  height: 1.7,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ReviewSection extends StatelessWidget {
  const _ReviewSection({required this.draft, required this.onEdit});
  final PublishDraft draft;
  final ValueChanged<int> onEdit;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _StepHeading(
        '¿Todo listo para\nhacer equipo?',
        'Revisa tu publicación. Puedes volver a cualquier sección y ajustar lo que necesites.',
      ),
      Row(
        children: [
          Pill(draft.category!.label, icon: draft.category!.icon),
          const Spacer(),
          TextButton(
            key: const Key('publish-edit-0'),
            onPressed: () => onEdit(0),
            child: const Text('Cambiar', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
      const SizedBox(height: 12),
      _ReviewBlock(
        title: 'El trabajo',
        onEdit: () => onEdit(1),
        editKey: const Key('publish-edit-1'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              draft.title.text.trim(),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 17,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              draft.description.text.trim(),
              style: const TextStyle(
                fontSize: 13,
                color: Palette.muted,
                height: 1.7,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _ReviewBlock(
        title: 'Lugar y fecha',
        onEdit: () => onEdit(2),
        editKey: const Key('publish-edit-2'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SummaryLine(
              Icons.map_outlined,
              '${draft.zone.label} · ${draft.location}',
            ),
            const SizedBox(height: 12),
            _SummaryLine(Icons.location_on_outlined, draft.address.text.trim()),
            const SizedBox(height: 12),
            _SummaryLine(
              Icons.calendar_today_outlined,
              draft.when.text.trim().isEmpty
                  ? 'A coordinar'
                  : draft.when.text.trim(),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _ReviewBlock(
        title: 'Presupuesto y materiales',
        onEdit: () => onEdit(3),
        editKey: const Key('publish-edit-3'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('S/ ${draft.amount.text.trim()}', style: editorial(34)),
            const SizedBox(height: 12),
            _SummaryLine(
              Icons.handyman_outlined,
              draft.materials.text.trim().isEmpty
                  ? 'Materiales a coordinar entre ambas partes'
                  : draft.materials.text.trim(),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ReviewBlock extends StatelessWidget {
  const _ReviewBlock({
    required this.title,
    required this.onEdit,
    required this.editKey,
    required this.child,
  });
  final String title;
  final VoidCallback onEdit;
  final Key editKey;
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
    decoration: BoxDecoration(
      color: Palette.white,
      border: Border.all(color: Palette.line),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: Palette.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              key: editKey,
              onPressed: onEdit,
              child: const Text('Editar', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 17, color: Palette.olive),
      const SizedBox(width: 9),
      Expanded(
        child: Text(text, style: const TextStyle(fontSize: 13, height: 1.6)),
      ),
    ],
  );
}
