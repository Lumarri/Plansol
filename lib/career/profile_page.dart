import 'package:flutter/material.dart';

import '../location/lima_locations.dart';
import '../location/location_fields.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../validators.dart';
import '../widgets.dart';
import 'worker_profile.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.store});
  final PlansolStore store;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mi perfil laboral')),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final profile = store.profile;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PersonAvatar(
                            initials: profile.initials,
                            color: Palette.sage,
                            size: 52,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(profile.name, style: heading(25)),
                                const SizedBox(height: 5),
                                Text(
                                  profile.headline.isEmpty
                                      ? 'Oficio y especialidad por añadir'
                                      : profile.headline,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: const Key('edit-profile'),
                            tooltip: 'Editar perfil',
                            onPressed: () async {
                              final saved = await Navigator.of(context)
                                  .push<bool>(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          EditProfilePage(store: store),
                                    ),
                                  );
                              if (saved == true && context.mounted) {
                                showToast(
                                  context,
                                  'Tu perfil está actualizado.',
                                );
                              }
                            },
                            icon: const Icon(Icons.edit_outlined, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Pill(
                            profile.district,
                            icon: Icons.location_on_outlined,
                          ),
                          Pill(
                            profile.available
                                ? 'Disponible para trabajar'
                                : 'Disponibilidad en pausa',
                            icon: profile.available
                                ? Icons.circle
                                : Icons.pause_rounded,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ProfileSection(
                  title: 'Completar perfil',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${profile.completedSections} de 5 secciones completas',
                        style: const TextStyle(
                          color: Palette.olive,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: profile.completedSections / 5,
                          minHeight: 3,
                          backgroundColor: Palette.sage,
                          color: Palette.clay,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Añade tu presentación, experiencia, habilidades y teléfono. Puedes postular sin completar todo.',
                        style: TextStyle(fontSize: 12, color: Palette.muted),
                      ),
                    ],
                  ),
                ),
                ProfileSection(
                  title: 'Acerca de mí',
                  child: Text(
                    profile.about.isEmpty
                        ? 'Cuenta qué te gusta hacer y cómo trabajas.'
                        : profile.about,
                    style: const TextStyle(color: Palette.muted),
                  ),
                ),
                ProfileSection(
                  title: 'Lo que sé hacer',
                  child: profile.specialties.isEmpty && profile.skills.isEmpty
                      ? const Text(
                          'Añade oficios y habilidades para encontrar trabajos que vayan contigo.',
                          style: TextStyle(color: Palette.muted),
                        )
                      : Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ...profile.specialties.map(
                              (category) =>
                                  Pill(category.label, icon: category.icon),
                            ),
                            ...profile.skills.map(
                              (skill) => Pill(
                                skill,
                                color: Palette.sage,
                                foreground: Palette.olive,
                              ),
                            ),
                          ],
                        ),
                ),
                ProfileSection(
                  title: 'Mi experiencia',
                  child: Text(
                    profile.experience.isEmpty
                        ? 'Tu experiencia también cuenta si trabajaste por tu cuenta o ayudando a tu comunidad.'
                        : profile.experience,
                    style: const TextStyle(color: Palette.muted),
                  ),
                ),
                ProfileSection(
                  title: 'Contacto para postular',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        profile.phone.isEmpty
                            ? 'Teléfono por añadir'
                            : profile.phone,
                      ),
                      if (profile.email.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        SelectableText(profile.email),
                      ],
                      const SizedBox(height: 12),
                      const Text(
                        'Podrás revisar este contacto antes de adjuntarlo a una propuesta.',
                        style: TextStyle(fontSize: 12, color: Palette.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const Key('profile-for-you'),
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: const Text('Ver trabajos para mí'),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Perfil local del prototipo. Los cambios duran esta sesión.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Palette.muted),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class ProfileSection extends StatelessWidget {
  const ProfileSection({super.key, required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 22),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Palette.line)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 14),
        Material(color: Colors.transparent, child: child),
      ],
    ),
  );
}

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, required this.store});
  final PlansolStore store;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.store.profile.name);
  late final headline = TextEditingController(
    text: widget.store.profile.headline,
  );
  late final about = TextEditingController(text: widget.store.profile.about);
  late final experience = TextEditingController(
    text: widget.store.profile.experience,
  );
  late final phone = TextEditingController(text: widget.store.profile.phone);
  late final email = TextEditingController(text: widget.store.profile.email);
  late final skills = TextEditingController(
    text: widget.store.profile.skills.join(', '),
  );
  late final specialties = {...widget.store.profile.specialties};
  late LimaZone zone = LimaLocations.find(widget.store.profile.district)!.zone;
  late String? district = widget.store.profile.district;
  late bool available = widget.store.profile.available;

  @override
  void dispose() {
    for (final controller in [
      name,
      headline,
      about,
      experience,
      phone,
      email,
      skills,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  List<String> get parsedSkills => skills.text
      .split(',')
      .map((skill) => skill.trim())
      .where((skill) => skill.isNotEmpty)
      .toSet()
      .toList();

  void save() {
    if (!form.currentState!.validate()) return;
    final saved = widget.store.updateProfile(
      WorkerProfile(
        name: name.text.trim(),
        headline: headline.text.trim(),
        about: about.text.trim(),
        experience: experience.text.trim(),
        phone: phone.text.trim().isEmpty ? '' : normalizePhone(phone.text),
        email: email.text.trim(),
        district: district!,
        available: available,
        specialties: specialties,
        skills: parsedSkills,
      ),
    );
    if (saved) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Editar mi perfil')),
    bottomNavigationBar: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: FilledButton(
          key: const Key('save-profile'),
          onPressed: save,
          child: const Text('Guardar mi perfil'),
        ),
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Tu perfil laboral', style: heading(29)),
              const SizedBox(height: 8),
              const Text(
                'Un perfil sencillo, a tu manera. Solo tu nombre y distrito son obligatorios.',
                style: TextStyle(color: Palette.muted),
              ),
              const SizedBox(height: 24),
              ProfileSection(
                title: 'Tu presentación',
                child: Column(
                  children: [
                    TextFormField(
                      key: const Key('profile-name'),
                      controller: name,
                      maxLength: 60,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Tu nombre'),
                      validator: (value) => (value?.trim().length ?? 0) < 2
                          ? 'Escribe tu nombre (mínimo 2 caracteres).'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('profile-headline'),
                      controller: headline,
                      maxLength: 100,
                      decoration: const InputDecoration(
                        labelText: 'A qué te dedicas',
                        hintText: 'Ej. Carpintería y reparaciones del hogar',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('profile-about'),
                      controller: about,
                      maxLength: 600,
                      minLines: 3,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Acerca de ti',
                        hintText: 'Qué sabes hacer y cómo te gusta trabajar',
                      ),
                    ),
                  ],
                ),
              ),
              ProfileSection(
                title: 'Tu zona de trabajo',
                child: Column(
                  children: [
                    LimaLocationFields(
                      keyPrefix: 'profile',
                      zone: zone,
                      district: district,
                      onZoneChanged: (value) {
                        if (value != null) {
                          setState(() {
                            zone = value;
                            district = null;
                          });
                        }
                      },
                      onDistrictChanged: (value) =>
                          setState(() => district = value),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Disponible para trabajar',
                        style: TextStyle(fontSize: 14),
                      ),
                      subtitle: const Text(
                        'Se muestra en tu perfil',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: available,
                      onChanged: (value) => setState(() => available = value),
                    ),
                  ],
                ),
              ),
              ProfileSection(
                title: 'Oficios y habilidades',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: Category.values
                          .where((c) => c != Category.all)
                          .map(
                            (category) => FilterChip(
                              key: Key('profile-category-${category.name}'),
                              label: Text(category.label),
                              selected: specialties.contains(category),
                              onSelected: (selected) => setState(
                                () => selected
                                    ? specialties.add(category)
                                    : specialties.remove(category),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      key: const Key('profile-skills'),
                      controller: skills,
                      maxLength: 408,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Habilidades, separadas por comas',
                        hintText: 'Pintura, armado de muebles, puntualidad',
                        helperText:
                            'Hasta 10 habilidades de 2 a 40 caracteres.',
                        helperMaxLines: 2,
                      ),
                      validator: (_) =>
                          parsedSkills.length > 10 ||
                              parsedSkills.any(
                                (skill) =>
                                    skill.length < 2 || skill.length > 40,
                              )
                          ? 'Usa hasta 10 habilidades de 2 a 40 caracteres.'
                          : null,
                    ),
                  ],
                ),
              ),
              ProfileSection(
                title: 'Tu experiencia',
                child: TextFormField(
                  key: const Key('profile-experience'),
                  controller: experience,
                  maxLength: 800,
                  minLines: 4,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Trabajos que has realizado',
                    hintText:
                        'Qué hiciste, durante cuánto tiempo y qué aprendiste.',
                  ),
                ),
              ),
              ProfileSection(
                title: 'Contacto para tus propuestas',
                child: Column(
                  children: [
                    TextFormField(
                      key: const Key('profile-phone'),
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      maxLength: 24,
                      decoration: const InputDecoration(
                        labelText: 'Celular peruano (opcional)',
                        hintText: '987 654 321',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? null
                          : validatePhone(value),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('profile-email'),
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      maxLength: 254,
                      decoration: const InputDecoration(
                        labelText: 'Correo (opcional)',
                      ),
                      validator: validateEmail,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'El teléfono seguirá siendo obligatorio al postular. Aquí puedes guardarlo para no repetirlo.',
                      style: TextStyle(fontSize: 12, color: Palette.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
