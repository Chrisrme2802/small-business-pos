import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/pos_controller.dart';
import '../../models/pedido.dart';
import '../icono_regalo.dart';
import '../stepper_cantidad.dart';
import '../../services/feedback_service.dart';

/// Abre el registro rápido de un **regalo**: solo piezas y motivo.
Future<void> mostrarDialogoRegalo(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _DialogoRegalo(),
  );
}

class _DialogoRegalo extends StatefulWidget {
  const _DialogoRegalo();

  @override
  State<_DialogoRegalo> createState() => _DialogoRegaloState();
}

class _DialogoRegaloState extends State<_DialogoRegalo> {
  static const _motivos = ['Tienda', 'Cliente', 'Familia', 'Personalizado'];

  final _nombre = TextEditingController();
  final _personalizado = TextEditingController();
  String? _motivo;
  int _puerco = 0;
  int _elote = 0;

  @override
  void dispose() {
    _nombre.dispose();
    _personalizado.dispose();
    super.dispose();
  }

  bool get _esPersonalizado => _motivo == 'Personalizado';

  bool get _puedeGuardar =>
      _puerco + _elote > 0 &&
      _motivo != null &&
      (!_esPersonalizado || _personalizado.text.trim().isNotEmpty);

  void _guardar() {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final motivo = _esPersonalizado ? _personalizado.text.trim() : _motivo!;

    context.read<PosController>().agregarPedido(
      cliente: _nombre.text,
      tarifa: TipoTarifa.publico,
      cantidadPuerco: _puerco,
      cantidadElote: _elote,
      gratis: true,
      motivoRegalo: motivo,
    );

    FeedbackService.exito();

    navigator.pop();
    messenger.showSnackBar(
      SnackBar(content: Text('Regalo registrado ($motivo)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          IconoRegalo(size: 22),
          SizedBox(width: 8),
          Text('Registrar regalo'),
        ],
      ),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StepperCantidad(
                etiqueta: 'Puerco',
                valor: _puerco,
                onChanged: (v) => setState(() => _puerco = v),
              ),
              const SizedBox(height: 10),
              StepperCantidad(
                etiqueta: 'Elote',
                valor: _elote,
                onChanged: (v) => setState(() => _elote = v),
              ),
              const SizedBox(height: 14),
              const Text(
                'Motivo',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final m in _motivos)
                    ChoiceChip(
                      label: Text(m),
                      selected: _motivo == m,
                      onSelected: (_) {
                        FeedbackService.toque();
                        setState(() => _motivo = m);
                      },
                    ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _esPersonalizado
                    ? Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: TextField(
                          controller: _personalizado,
                          autofocus: true,
                          textCapitalization: TextCapitalization.sentences,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Especificar motivo',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nombre,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Para quién (opcional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _puedeGuardar ? _guardar : null,
          child: const Text('Registrar'),
        ),
      ],
    );
  }
}
