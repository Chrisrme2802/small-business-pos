import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/pos_controller.dart';
import '../services/feedback_service.dart';
import '../theme/fogon_colores.dart';

/// Campo de texto con autocompletado de clientes frecuentes y botón **X**
/// en cada sugerencia para ocultarla sin borrar el historial.
class CampoBusquedaAutocompletado extends StatelessWidget {
  final String labelText;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSelected;
  final Key? fieldKey;

  const CampoBusquedaAutocompletado({
    super.key,
    this.fieldKey,
    this.labelText = 'Nombre (opcional, vacío = Mostrador)',
    required this.onChanged,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final p = context.watch<PosController>();

    return Autocomplete<String>(
      key: fieldKey,
      optionsBuilder: (v) => p.clientesFrecuentes.where(
        (cliente) => cliente.toLowerCase().contains(v.text.toLowerCase()),
      ),
      onSelected: onSelected,
      fieldViewBuilder: (ctx, ctrl, focus, _) => TextField(
        controller: ctrl,
        focusNode: focus,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: labelText,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: onChanged,
      ),
      optionsViewBuilder: (ctx, onOptionSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            color: c.tarjeta,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: c.borde),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (_, index) {
                  final option = options.elementAt(index);
                  return ListTile(
                    dense: true,
                    title: Text(option),
                    onTap: () => onOptionSelected(option),
                    trailing: IconButton(
                      tooltip: 'Quitar de sugerencias',
                      icon: Icon(Icons.close, size: 18, color: c.tintaSuave),
                      onPressed: () {
                        FeedbackService.toque();
                        context.read<PosController>().ocultarClienteSugerido(
                          option,
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
