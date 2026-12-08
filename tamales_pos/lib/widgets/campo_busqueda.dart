import 'package:flutter/material.dart';

import '../services/feedback_service.dart';

/// Campo de búsqueda con lupa y una **X** para limpiarlo.
///
/// La X aparece solo cuando hay texto. Al tocarla borra el campo y avisa con
/// `onChanged('')` para que la pantalla quite también el filtro.
class CampoBusqueda extends StatelessWidget {
  /// Controlador del texto; lo crea y libera la pantalla que usa el campo.
  final TextEditingController controller;

  /// Texto de ayuda cuando el campo está vacío.
  final String hint;

  /// Se llama con el texto actual cada vez que cambia (y con `''` al limpiar).
  final ValueChanged<String> onChanged;

  /// Crea una instancia de [CampoBusqueda].
  const CampoBusqueda({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: hint,
        isDense: true,
        border: const OutlineInputBorder(),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, valor, _) {
            if (valor.text.isEmpty) return const SizedBox.shrink();
            return IconButton(
              tooltip: 'Limpiar búsqueda',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () {
                FeedbackService.toque();
                controller.clear();
                onChanged('');
              },
            );
          },
        ),
      ),
    );
  }
}
