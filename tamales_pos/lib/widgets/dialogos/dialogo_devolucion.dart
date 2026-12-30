import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/pos_controller.dart';
import '../../services/feedback_service.dart';
import '../stepper_cantidad.dart';

/// Abre el diálogo reutilizable para registrar una devolución de [cliente].
Future<void> mostrarDialogoDevolucionCliente(
  BuildContext context, {
  required String cliente,
}) async {
  int devPuerco = 0;
  int devElote = 0;
  bool aCongelado = true;

  final confirmar = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text('Devolución · $cliente'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Se registrará un abono en la cuenta de $cliente sin modificar sus pedidos anteriores.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              StepperCantidad(
                etiqueta: 'Puerco devueltos',
                valor: devPuerco,
                onChanged: (v) => setS(() => devPuerco = v),
              ),
              const SizedBox(height: 12),
              StepperCantidad(
                etiqueta: 'Elote devueltos',
                valor: devElote,
                onChanged: (v) => setS(() => devElote = v),
              ),
              const SizedBox(height: 16),
              const Text(
                'Reingresar tamales a:',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Congelado')),
                  ButtonSegment(value: false, label: Text('Listo (calientes)')),
                ],
                selected: {aCongelado},
                onSelectionChanged: (s) => setS(() => aCongelado = s.first),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: (devPuerco + devElote) > 0
                ? () => Navigator.pop(ctx, true)
                : null,
            child: const Text('Registrar devolución'),
          ),
        ],
      ),
    ),
  );

  if (confirmar == true && context.mounted) {
    FeedbackService.exito();
    context.read<PosController>().registrarDevolucionCliente(
      cliente: cliente,
      devueltosPuerco: devPuerco,
      devueltosElote: devElote,
      regresarACongelado: aCongelado,
    );
  }
}
