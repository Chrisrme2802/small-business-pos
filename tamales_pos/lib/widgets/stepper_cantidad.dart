import 'package:flutter/material.dart';

import '../theme/fogon_colores.dart';
import '../services/feedback_service.dart';

/// Control táctil con botones circulares y un número central tocable para
/// escribir cualquier cantidad exacta a mano.
class StepperCantidad extends StatelessWidget {
  final String? etiqueta;
  final int valor;
  final int maximo;
  final bool mostrarBotonesDeCinco;
  final ValueChanged<int> onChanged;

  const StepperCantidad({
    super.key,
    this.etiqueta,
    required this.valor,
    required this.onChanged,
    this.maximo = 9999,
    this.mostrarBotonesDeCinco = true,
  });

  Future<void> _editarManualmente(BuildContext context) async {
    final nuevoValor = await showDialog<int>(
      context: context,
      builder: (_) => _DialogoCantidadExacta(
        titulo: etiqueta ?? 'Cantidad',
        valorInicial: valor,
      ),
    );

    if (nuevoValor != null) {
      onChanged(nuevoValor.clamp(0, maximo));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final puedeRestar = valor > 0;
    final puedeSumar = valor < maximo;

    void cambiar(int nuevo) {
      FeedbackService.toque();
      onChanged(nuevo.clamp(0, maximo));
    }

    final estiloBoton = IconButton.styleFrom(
      backgroundColor: c.completado,
      foregroundColor: c.sobreFuerte,
      disabledBackgroundColor: c.tinta.withValues(alpha: 0.08),
      disabledForegroundColor: c.tinta.withValues(alpha: 0.30),
    );

    final control = Row(
      mainAxisSize: etiqueta == null ? MainAxisSize.min : MainAxisSize.max,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (mostrarBotonesDeCinco)
          IconButton(
            style: estiloBoton,
            visualDensity: VisualDensity.compact,
            onPressed: puedeRestar
                ? () => cambiar((valor - 5).clamp(0, maximo))
                : null,
            icon: Text(
              '-5',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: puedeRestar
                    ? c.sobreFuerte
                    : c.tinta.withValues(alpha: 0.30),
              ),
            ),
          ),
        IconButton(
          style: estiloBoton,
          onPressed: puedeRestar
              ? () => cambiar((valor - 1).clamp(0, maximo))
              : null,
          icon: const Icon(Icons.remove),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _editarManualmente(context),
          child: Container(
            constraints: const BoxConstraints(minWidth: 52),
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            decoration: BoxDecoration(
              color: c.tinta.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$valor',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                decoration: TextDecoration.underline,
                decorationStyle: TextDecorationStyle.dotted,
              ),
            ),
          ),
        ),
        IconButton(
          style: estiloBoton,
          onPressed: puedeSumar
              ? () => cambiar((valor + 1).clamp(0, maximo))
              : null,
          icon: const Icon(Icons.add),
        ),
        if (mostrarBotonesDeCinco)
          IconButton(
            style: estiloBoton,
            visualDensity: VisualDensity.compact,
            onPressed: puedeSumar
                ? () => cambiar((valor + 5).clamp(0, maximo))
                : null,
            icon: Text(
              '+5',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: puedeSumar
                    ? c.sobreFuerte
                    : c.tinta.withValues(alpha: 0.30),
              ),
            ),
          ),
      ],
    );

    if (etiqueta == null) return control;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta!,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        control,
      ],
    );
  }
}

class _DialogoCantidadExacta extends StatefulWidget {
  final String titulo;
  final int valorInicial;

  const _DialogoCantidadExacta({
    required this.titulo,
    required this.valorInicial,
  });

  @override
  State<_DialogoCantidadExacta> createState() => _DialogoCantidadExactaState();
}

class _DialogoCantidadExactaState extends State<_DialogoCantidadExacta> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.valorInicial}');
    _ctrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _ctrl.text.length,
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _confirmar() {
    final parsed = int.tryParse(_ctrl.text.trim());
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titulo),
      content: TextField(
        controller: _ctrl,
        keyboardType: TextInputType.number,
        autofocus: true,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        decoration: const InputDecoration(
          labelText: 'Cantidad exacta',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (_) => _confirmar(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _confirmar, child: const Text('Aceptar')),
      ],
    );
  }
}
