import '../models.dart';

/// A small, editable work profile. Contact is only attached when applying.
class WorkerProfile {
  WorkerProfile({
    this.name = 'Alex',
    this.headline = '',
    this.about = '',
    this.experience = '',
    this.district = 'Barranco',
    this.phone = '',
    this.email = '',
    this.available = true,
    Iterable<Category> specialties = const [],
    Iterable<String> skills = const [],
  }) : specialties = Set.unmodifiable(specialties),
       skills = List.unmodifiable(skills);

  final String name, headline, about, experience, district, phone, email;
  final bool available;
  final Set<Category> specialties;
  final List<String> skills;

  String get initials => name
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .map((word) => word.isEmpty ? '' : word[0])
      .join()
      .toUpperCase();

  int get completedSections => [
    headline.isNotEmpty,
    about.isNotEmpty,
    experience.isNotEmpty,
    specialties.isNotEmpty || skills.isNotEmpty,
    phone.isNotEmpty,
  ].where((complete) => complete).length;
}
