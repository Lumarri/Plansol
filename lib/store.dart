import 'package:flutter/material.dart';

import 'models.dart';
import 'location/lima_locations.dart';
import 'validators.dart';

class PlansolStore extends ChangeNotifier {
  String location = 'Barranco, Lima';
  final Set<String> savedIds = {};
  final List<Application> applications = [];
  final List<Job> jobs = [
    const Job(
      id: 'shelves',
      title: 'Unas repisas para mi rincón favorito',
      description: 'Quiero instalar tres repisas de madera en la sala. Busco a alguien que me ayude a medir, nivelar y dejarlas bien firmes. Tengo las repisas y los soportes; solo hacen falta tus herramientas y buenas manos.',
      category: Category.repairs,
      amount: 120,
      location: 'Barranco',
      owner: 'Lucía M.',
      initials: 'LM',
      color: Color(0xFFE8ECDD),
      time: 'Hace 25 min',
      when: 'Mañana, por la mañana',
      duration: '2 a 3 horas',
      materials: 'Lucía aporta repisas y soportes. Tú llevas las herramientas.',
      applicants: 3,
    ),
    const Job(
      id: 'garden',
      title: 'Darle nueva vida a mi pequeño jardín',
      description: 'Mi jardín necesita un poco de cariño: podar dos arbustos, retirar las hojas secas y trasplantar cuatro plantas. Son unos 15 m². Me gustaría recibir consejos para seguir cuidándolo.',
      category: Category.garden,
      amount: 180,
      location: 'Miraflores',
      owner: 'Jorge R.',
      initials: 'JR',
      color: Color(0xFFE9EDDF),
      time: 'Hace 1 h',
      when: 'Este fin de semana',
      duration: 'Medio día',
      materials:
          'Hay abono y macetas disponibles. Traer herramientas de jardinería.',
      applicants: 5,
    ),
    const Job(
      id: 'moving',
      title: 'Una mano con mi mudanza',
      description: 'Necesito ayuda para llevar unas 12 cajas, un escritorio y una silla a mi nuevo departamento. Ambos lugares están en Barranco y tienen ascensor. No hace falta camión: ya tengo una movilidad.',
      category: Category.moving,
      amount: 150,
      location: 'Barranco',
      owner: 'Mateo C.',
      initials: 'MC',
      color: Color(0xFFF4E6D8),
      time: 'Hace 2 h',
      when: 'Hoy, por la tarde',
      duration: '3 horas',
      materials: 'La movilidad y las cajas ya están listas.',
      urgent: true,
      applicants: 2,
    ),
    const Job(
      id: 'paint',
      title: 'Un poco de color para mi cafetería',
      description: 'Busco a alguien creativo para pintar un pequeño mural botánico en la entrada de mi cafetería. La pared mide 2 × 2 metros. Podemos conversar sobre la propuesta y los colores antes de comenzar.',
      category: Category.creative,
      amount: 350,
      location: 'Santiago de Surco',
      owner: 'Valentina P.',
      initials: 'VP',
      color: Color(0xFFF1E3DC),
      time: 'Hace 3 h',
      when: 'La próxima semana',
      duration: '1 a 2 días',
      materials:
          'El presupuesto incluye materiales. Definiremos los colores juntos.',
      applicants: 4,
    ),
    const Job(
      id: 'home',
      title: 'Dejar mi depa listo para recibir visitas',
      description: 'Necesito una limpieza general de un departamento de dos habitaciones: cocina, baño y sala. Tengo todos los productos. Busco a una persona cuidadosa y puntual.',
      category: Category.home,
      amount: 100,
      location: 'Miraflores',
      owner: 'Andrea S.',
      initials: 'AS',
      color: Color(0xFFE6EBE6),
      time: 'Hace 4 h',
      when: 'El viernes',
      duration: '4 horas',
      materials: 'Andrea proporciona todos los productos de limpieza.',
      applicants: 6,
    ),
    const Job(
      id: 'care',
      title: 'Paseos para un compañero de cuatro patas',
      description: 'Busco a alguien que pasee a Bruno, mi perrito de 4 años, durante una hora por la mañana. Es tranquilo y le encanta el parque. Empezaríamos con tres paseos esta semana.',
      category: Category.care,
      amount: 90,
      location: 'Barranco',
      owner: 'Diego F.',
      initials: 'DF',
      color: Color(0xFFF0EBDD),
      time: 'Hace 5 h',
      when: 'Tres mañanas esta semana',
      duration: '1 hora por paseo',
      materials: 'Diego entrega correa, arnés y bolsas.',
      applicants: 2,
    ),
  ];

  late final List<Agreement> agreements = [
    Agreement(
      id: 'demo-agreement',
      job: jobs.firstWhere((job) => job.id == 'garden'),
      amount: 180,
      scope: 'Podar dos arbustos, retirar hojas secas y trasplantar cuatro plantas en un jardín de 15 m². Jorge aporta abono y macetas; tú llevas las herramientas.',
      when: 'Este fin de semana · 9:00 a. m.',
      duration: 'Medio día',
    ),
  ];

  void toggleSaved(Job job) {
    savedIds.contains(job.id) ? savedIds.remove(job.id) : savedIds.add(job.id);
    notifyListeners();
  }

  bool hasApplied(Job job) => applications.any((a) => a.job.id == job.id);

  bool apply(
    Job job,
    int amount,
    String message, {
    required String phone,
    String? email,
  }) {
    if (hasApplied(job) || job.isMine) return false;
    if (validatePhone(phone) != null || validateEmail(email) != null) {
      return false;
    }
    applications.insert(
      0,
      Application(
        job: job,
        amount: amount,
        message: message,
        phone: normalizePhone(phone),
        email: email == null || email.trim().isEmpty ? null : email.trim(),
      ),
    );
    notifyListeners();
    return true;
  }

  void publish(Job job) {
    jobs.insert(0, job);
    notifyListeners();
  }

  void setLocation(String value) {
    final district = LimaLocations.find(value);
    if (district == null) return;
    location = '${district.name}, Lima';
    notifyListeners();
  }

  void advanceAgreement(Agreement agreement) {
    if (agreement.status == AgreementStatus.pending && !agreement.sentByMe) {
      agreement.status = AgreementStatus.active;
    } else if (agreement.status == AgreementStatus.active) {
      agreement.status = AgreementStatus.done;
    }
    notifyListeners();
  }

  void proposeAgreement(Job job, int amount, String scope, String when) {
    agreements.insert(
      0,
      Agreement(
        id: 'agreement-${DateTime.now().microsecondsSinceEpoch}',
        job: job,
        amount: amount,
        scope: scope,
        when: when,
        sentByMe: true,
      ),
    );
    notifyListeners();
  }
}
