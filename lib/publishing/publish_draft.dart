import 'package:flutter/material.dart';

import '../models.dart';
import '../location/lima_locations.dart';
import '../theme.dart';
import '../validators.dart';

/// One draft shared by the publishing routes; going back never resets a field.
class PublishDraft extends ChangeNotifier {
  PublishDraft({required String initialLocation}) {
    final district =
        LimaLocations.find(initialLocation) ?? LimaLocations.districts.first;
    location = district.name;
    zone = district.zone;
    for (final controller in [
      title,
      description,
      amount,
      when,
      materials,
      address,
    ]) {
      controller.addListener(notifyListeners);
    }
  }

  final title = TextEditingController();
  final description = TextEditingController();
  final amount = TextEditingController();
  final when = TextEditingController();
  final materials = TextEditingController();
  final address = TextEditingController();
  Category? category;
  String? location;
  late LimaZone zone;

  void selectCategory(Category value) {
    if (value == Category.all) return;
    category = value;
    notifyListeners();
  }

  void selectLocation(String value) {
    final district = LimaLocations.find(value);
    if (district == null) return;
    location = district.name;
    zone = district.zone;
    notifyListeners();
  }

  void selectZone(LimaZone value) {
    if (value == zone) return;
    zone = value;
    location = null;
    notifyListeners();
  }

  int? get firstInvalidStep {
    if (category == null || category == Category.all) return 0;
    if (validateJobTitle(title.text) != null ||
        validateJobDescription(description.text) != null) {
      return 1;
    }
    if (LimaLocations.find(location)?.zone != zone ||
        validateJobAddress(address.text) != null ||
        when.text.length > 80) {
      return 2;
    }
    if (validateAmount(amount.text) != null || materials.text.length > 200) {
      return 3;
    }
    return null;
  }

  Job toJob({String initials = 'AL'}) {
    if (firstInvalidStep != null) {
      throw StateError('The publishing draft is incomplete.');
    }
    return Job(
      id: 'job-${DateTime.now().microsecondsSinceEpoch}',
      title: title.text.trim(),
      description: description.text.trim(),
      category: category!,
      amount: int.parse(amount.text.trim()),
      location: location!,
      address: address.text.trim(),
      owner: 'Tú',
      initials: initials,
      color: Palette.sage,
      isMine: true,
      when: when.text.trim().isEmpty ? 'A coordinar' : when.text.trim(),
      materials: materials.text.trim().isEmpty
          ? 'A coordinar entre ambas partes'
          : materials.text.trim(),
    );
  }

  @override
  void dispose() {
    for (final controller in [
      title,
      description,
      amount,
      when,
      materials,
      address,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }
}
