String? validateAmount(String? value) {
  final amount = int.tryParse(value?.trim() ?? '');
  return amount == null || amount < 1 || amount > 100000
      ? 'Escribe un monto entero entre S/ 1 y S/ 100 000.'
      : null;
}

String? validateApplicationMessage(String? value) {
  final length = value?.trim().length ?? 0;
  if (length < 15) return 'Cuéntale cómo puedes ayudar (mínimo 15 caracteres).';
  if (length > 600) return 'Usa un máximo de 600 caracteres.';
  return null;
}

String? validateJobTitle(String? value) {
  final length = value?.trim().length ?? 0;
  if (length < 8) return 'Escribe un título de al menos 8 caracteres.';
  if (length > 80) return 'Usa un máximo de 80 caracteres.';
  return null;
}

String? validateJobDescription(String? value) {
  final length = value?.trim().length ?? 0;
  if (length < 20) return 'Añade un poco de detalle (mínimo 20 caracteres).';
  if (length > 1200) return 'Usa un máximo de 1200 caracteres.';
  return null;
}

String? validateJobAddress(String? value) {
  final length = value?.trim().length ?? 0;
  if (length < 8) {
    return 'Escribe la dirección del trabajo (mínimo 8 caracteres).';
  }
  if (length > 180) return 'Usa un máximo de 180 caracteres.';
  return null;
}

String normalizePhone(String value) {
  var phone = value.trim().replaceAll(RegExp(r'[\s()\-]'), '');
  if (RegExp(r'^9\d{8}$').hasMatch(phone)) phone = '+51$phone';
  if (RegExp(r'^519\d{8}$').hasMatch(phone)) phone = '+$phone';
  return phone;
}

String? validatePhone(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'Deja un teléfono para que puedan contactarte.';
  }
  return RegExp(r'^\+519\d{8}$').hasMatch(normalizePhone(value))
      ? null
      : 'Usa un celular peruano de 9 dígitos que empiece por 9.';
}

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return null;
  final parts = email.split('@');
  final valid =
      email.length <= 254 &&
      parts.length == 2 &&
      parts.first.length <= 64 &&
      !parts.first.startsWith('.') &&
      !parts.first.endsWith('.') &&
      !parts.first.contains('..') &&
      RegExp(
        r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)+$",
      ).hasMatch(email);
  return valid ? null : 'Escribe un correo válido o deja este campo vacío.';
}
