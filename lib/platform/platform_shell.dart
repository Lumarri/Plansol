import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';
import 'api.dart';
import 'auth_page.dart';
import 'components.dart';
import 'search_page.dart';
import 'candidate_pages.dart';
import 'employer_pages.dart';
import 'communication_pages.dart';

class EmploymentShell extends StatefulWidget {
  const EmploymentShell({super.key, this.model});
  final EmploymentModel? model;
  @override
  State<EmploymentShell> createState() => _EmploymentShellState();
}

class _EmploymentShellState extends State<EmploymentShell> {
  late final model = widget.model ?? EmploymentModel();
  int tab = 0;
  String? previousOrganization;
  String previousUser = '';
  @override
  void initState() {
    super.initState();
    model.addListener(changed);
    model.initialize();
  }

  void changed() {
    if (!mounted) return;
    setState(() {
      if (previousOrganization != model.organization ||
          previousUser != model.userId) {
        tab = 0;
      }
      previousOrganization = model.organization;
      previousUser = model.userId;
    });
  }

  @override
  void dispose() {
    model.removeListener(changed);
    if (widget.model == null) model.dispose();
    super.dispose();
  }

  Future<void> select(int value) async {
    if (value != 0 && !await requireSession(context, model)) return;
    if (mounted) setState(() => tab = value);
  }

  double navHeight(BuildContext context, List<String> labels) {
    final scaler = MediaQuery.textScalerOf(context);
    final width = MediaQuery.sizeOf(context).width / labels.length - 12;
    double height = 64;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontFamily: 'DM Sans',
            fontSize: 11,
            height: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: width);
      height = max(height, painter.height + 48);
      painter.dispose();
    }
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final employer = model.organization != null;
    final labels = employer
        ? ['Vacantes', 'Candidatos', 'Mensajes', 'Empresa']
        : ['Buscar', 'Mis empleos', 'Mensajes', 'Perfil'];
    final icons = employer
        ? [
            Icons.work_outline,
            Icons.people_outline,
            Icons.chat_bubble_outline,
            Icons.business_outlined,
          ]
        : [
            Icons.search,
            Icons.work_outline,
            Icons.chat_bubble_outline,
            Icons.person_outline,
          ];
    final pages = employer
        ? <Widget>[
            EmployerJobsPage(
              key: ValueKey('jobs:${model.organization}'),
              model: model,
            ),
            EmployerJobsPage(
              key: ValueKey('candidates:${model.organization}'),
              model: model,
              candidates: true,
            ),
            MessagesPage(
              key: ValueKey('messages:${model.userId}'),
              model: model,
            ),
            CompanyWorkspace(key: ValueKey(model.organization), model: model),
          ]
        : <Widget>[
            EmploymentSearch(model: model),
            if (model.signedIn)
              MyJobsPage(
                key: ValueKey('myjobs:${model.userId}:$tab'),
                model: model,
              )
            else
              const SizedBox.shrink(),
            if (model.signedIn)
              MessagesPage(
                key: ValueKey('messages:${model.userId}:$tab'),
                model: model,
              )
            else
              const SizedBox.shrink(),
            if (model.signedIn)
              AccountPage(model: model)
            else
              const SizedBox.shrink(),
          ];
    return Scaffold(
      appBar: AppBar(
        title: const Brand(small: true),
        actions: [
          IconButton(
            tooltip: 'Novedades',
            onPressed: () async {
              if (!await requireSession(context, model) || !context.mounted) {
                return;
              }
              await openPage(context, NotificationsPage(model: model));
            },
            icon: const Icon(Icons.notifications_none),
          ),
          IconButton(
            tooltip: model.signedIn
                ? 'Cambiar espacio o cuenta'
                : 'Entrar a Plansol',
            onPressed: () async {
              if (!await requireSession(context, model) || !context.mounted) {
                return;
              }
              await openPage(context, AccountPage(model: model));
            },
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: model.restoring
          ? const Center(child: CircularProgressIndicator())
          : model.sessionError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: FailureView(
                  message: model.sessionError!,
                  retry: model.initialize,
                ),
              ),
            )
          : IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        height: navHeight(context, labels),
        selectedIndex: tab,
        onDestinationSelected: select,
        destinations: [
          for (var i = 0; i < labels.length; i++)
            NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
        ],
      ),
    );
  }
}

class AccountPage extends StatelessWidget {
  const AccountPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      if (!model.signedIn) {
        return ContentPage(
          title: 'Tu cuenta',
          children: [
            FilledButton(
              onPressed: () => openPage(context, AccessPage(model: model)),
              child: const Text('Iniciar sesión'),
            ),
          ],
        );
      }
      return ContentPage(
        title: 'Tu cuenta',
        children: [
          Text(
            '${model.user?['name']}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            '${model.user?['account_email']}',
            style: const TextStyle(color: Palette.muted),
          ),
          const SectionLabel('Como candidato'),
          OutlinedButton(
            onPressed: () =>
                openPage(context, CandidateProfilePage(model: model)),
            child: const Text('Editar mi perfil laboral'),
          ),
          OutlinedButton(
            onPressed: () => openPage(context, ResumeLibraryPage(model: model)),
            child: const Text('Mis versiones de CV'),
          ),
          OutlinedButton(
            onPressed: () => openPage(context, AlertsPage(model: model)),
            child: const Text('Mis alertas de empleo'),
          ),
          if (model.organization != null)
            TextButton(
              onPressed: () {
                model.switchOrganization(null);
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              child: const Text('Ir al espacio candidato'),
            ),
          const SectionLabel(
            'Como empleador',
            detail: 'Publica para tu negocio, organización o para un trabajo puntual.',
          ),
          for (final membership in model.memberships)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${membership['name']}'),
              subtitle: Text(stateLabel(membership['verification'])),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                model.switchOrganization('${membership['org_id']}');
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
            ),
          OutlinedButton(
            onPressed: () => openPage(context, CompanyEditor(model: model)),
            child: const Text('Crear espacio de empleador'),
          ),
          OutlinedButton(
            onPressed: () =>
                openPage(context, AcceptInvitationPage(model: model)),
            child: const Text('Aceptar invitación al equipo'),
          ),
          if (model.moderator) ...[
            const SectionLabel('Plataforma'),
            OutlinedButton(
              onPressed: () => openPage(context, ModerationPage(model: model)),
              child: const Text('Abrir moderación'),
            ),
          ],
          const SectionLabel('Mi cuenta y mis datos'),
          ActionButton(
            secondary: true,
            label: 'Exportar mis datos',
            run: () => exportAccount(model),
          ),
          ActionButton(
            secondary: true,
            label: 'Cerrar sesión',
            run: () async {
              await model.logout();
              if (context.mounted) {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            },
          ),
          TextButton(
            onPressed: () => openPage(context, DeleteAccountPage(model: model)),
            child: const Text('Solicitar eliminación de mi cuenta'),
          ),
          const SizedBox(height: 20),
          const Text(
            'Plansol · Lima, Perú\nPrecios en soles · Hora de Lima',
            style: TextStyle(color: Palette.muted, fontSize: 12),
          ),
        ],
      );
    },
  );
}

class AcceptInvitationPage extends StatefulWidget {
  const AcceptInvitationPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  State<AcceptInvitationPage> createState() => _AcceptInvitationPageState();
}

class _AcceptInvitationPageState extends State<AcceptInvitationPage> {
  final code = TextEditingController();
  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Aceptar invitación',
    bottom: ActionButton(
      label: 'Unirme al equipo',
      run: () async {
        await widget.model.api.post('invitations', {'code': code.text});
        await widget.model.refreshSession();
        if (context.mounted) {
          notice(
            context,
            'Ya formas parte del equipo. Elige el espacio desde Tu cuenta.',
          );
          Navigator.pop(context);
        }
      },
    ),
    children: [
      Text(
        'La invitación debe estar dirigida a ${widget.model.user?['account_email']}.',
      ),
      const SizedBox(height: 20),
      EntryField(
        label: 'Código que te compartió el empleador',
        controller: code,
        limit: 200,
      ),
    ],
  );
}

class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key, required this.model});
  final EmploymentModel model;
  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final confirmation = TextEditingController();
  @override
  void dispose() {
    confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ContentPage(
    title: 'Eliminar mi cuenta',
    bottom: ActionButton(
      label: 'Eliminar mi cuenta',
      run: () async {
        await widget.model.api.delete('me', {'confirm': confirmation.text});
        widget.model.expire();
        if (context.mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      },
    ),
    children: [
      const Text(
        'Se borrarán tu perfil actual, sesiones, búsquedas y borradores. Los expedientes ya enviados, mensajes y decisiones se conservarán en el historial compartido. Si eres el único propietario de un espacio, primero transfiere la propiedad a otro miembro activo.',
      ),
      const SizedBox(height: 20),
      EntryField(
        label: 'Escribe ELIMINAR para confirmar',
        controller: confirmation,
        limit: 20,
      ),
    ],
  );
}
