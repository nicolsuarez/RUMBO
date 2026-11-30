import 'package:flutter/material.dart';

class RegisterPersonalInfoPage extends StatelessWidget {
  const RegisterPersonalInfoPage({
    super.key,
    required this.name,
    required this.phone,
    required this.username,
    required this.birthDate,
    required this.onPickBirthDate,
  });

  final TextEditingController name, phone, username;
  final DateTime? birthDate;
  final VoidCallback onPickBirthDate;

  static bool isAdult(DateTime birth, DateTime today) {
    final limit = DateTime(today.year - 18, today.month, today.day);
    return !birth.isAfter(limit);
  }

  static String? validateName(String? value) {
    final name = (value ?? '').trim();

    if (name.isEmpty) {
      return 'Ingresa tu nombre completo.';
    }

    if (name.length < 3) {
      return 'El nombre debe tener al menos 3 caracteres.';
    }

    return null;
  }

  static String? validateUsername(String? value) {
    final username = (value ?? '').trim();

    if (username.isEmpty) {
      return 'Ingresa un nombre de usuario.';
    }

    if (RegExp(r'\s').hasMatch(username)) {
      return 'No se permiten espacios.';
    }

    if (RegExp(r'[A-Z]').hasMatch(username)) {
      return 'Utiliza únicamente letras minúsculas.';
    }

    if (RegExp(r'[^a-z0-9_]').hasMatch(username)) {
      return 'Solo se permiten letras, números y _.';
    }

    if (username.length < 3) {
      return 'Debe tener al menos 3 caracteres.';
    }

    if (username.length > 20) {
      return 'Debe tener máximo 20 caracteres.';
    }

    return null;
  }

  static String? validatePhone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');

    if (digits.isEmpty) {
      return 'Ingresa tu número de teléfono.';
    }

    if (digits.length < 7 || digits.length > 15) {
      return 'El teléfono debe tener entre 7 y 15 dígitos.';
    }

    return null;
  }

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      Text(
        'Háblanos más de ti',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 15),
      TextFormField(
        controller: name,
        textCapitalization: TextCapitalization.words,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        decoration: const InputDecoration(
          labelText: 'Nombre completo',
          helperText: 'Mínimo 3 caracteres.',
          hintText: 'Ejemplo: Maria Perez',
          errorMaxLines: 2,
        ),
        validator: validateName,
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: phone,
        keyboardType: TextInputType.phone,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        decoration: const InputDecoration(
          labelText: 'Teléfono',
          helperText: 'Entre 7 y 15 dígitos.',
          errorMaxLines: 2,
        ),
        validator: validatePhone,
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: username,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.none,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        decoration: const InputDecoration(
          labelText: 'Nombre de usuario',
          hintText: 'Ejemplo: maria_perez',
          helperText: '3 a 20 caracteres: minúsculas, números y _.',
          helperMaxLines: 2,
          errorMaxLines: 2,
        ),
        validator: validateUsername,
      ),
      const SizedBox(height: 14),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Fecha de nacimiento'),
        subtitle: Text(
          birthDate == null
              ? 'Selecciona tu fecha (18 años o más)'
              : '${birthDate!.day.toString().padLeft(2, '0')}/${birthDate!.month.toString().padLeft(2, '0')}/${birthDate!.year}',
        ),
        trailing: const Icon(Icons.calendar_today_outlined),
        onTap: onPickBirthDate,
      ),
    ],
  );
}
