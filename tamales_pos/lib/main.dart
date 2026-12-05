import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import 'controllers/pos_controller.dart';
import 'services/notificaciones_service.dart';
import 'services/preferencias_app.dart';
import 'models/configuracion_precios.dart';
import 'screens/operacion_screen.dart';
import 'screens/resumen_screen.dart';
import 'screens/tomar_pedido_screen.dart';
import 'screens/login_screen.dart';
import 'theme/fogon_colores.dart';
import 'theme/fogon_tema.dart';
import 'widgets/switch_tema.dart';
import 'widgets/pantalla_carga.dart';
import 'services/feedback_service.dart';

/// Variables de entorno
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_KEY');

const esProduccion = String.fromEnvironment('ENTORNO') == 'prod';

/// Variables de la app
/// Controlador global del modo claro/oscuro de la aplicación.
final ValueNotifier<ThemeMode> temaActual = ValueNotifier(ThemeMode.light);

Future<void> alternarTema(bool oscuro) async {
  final nuevoModo = oscuro ? ThemeMode.dark : ThemeMode.light;
  temaActual.value = nuevoModo;
  await PreferenciasApp.guardar(nuevoModo);
}

/// Variables de la app DEV
/// Cambia a `true` temporalmente para diseñar LoginScreen sin cerrar sesión.
const _forzarLoginDev = false;
const _forzarCargaDev = false;

/// Punto de entrada principal de la aplicación **Tamales POS**.
/// Inicializa el formato regional en español de México (`es_MX`), conecta el
/// cliente de Supabase e inyecta una instancia global de [PosController].
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_MX');

  temaActual.value = await PreferenciasApp.cargar();
  await FeedbackService.inicializar();

  assert(_supabaseUrl.isNotEmpty, 'Falta --dart-define-from-file=env/dev.json');

  await Supabase.initialize(url: _supabaseUrl, publishableKey: _supabaseKey);

  runApp(const Raiz());
}

/// Widget raíz que configura el tema Material 3 y alterna entre la pantalla
/// de carga inicial y la interfaz principal del punto de venta.
class TamalesApp extends StatefulWidget {
  /// Maneja login
  final bool logueado;

  /// Crea una instancia de [TamalesApp].
  const TamalesApp({super.key, required this.logueado});

  @override
  State<TamalesApp> createState() => _TamalesAppState();
}

class _TamalesAppState extends State<TamalesApp> {
  /// Evita salir de `PantallaCarga` antes de que termine el "pop" final.
  bool _animacionCargaLista = false;

  @override
  void didUpdateWidget(covariant TamalesApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.logueado) {
      _animacionCargaLista = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: temaActual,
      builder: (context, modo, _) {
        return MaterialApp(
          title: 'Fogón',
          debugShowCheckedModeBanner: false,
          theme: FogonTema.claro(),
          darkTheme: FogonTema.oscuro(),
          themeMode: modo,
          home: !widget.logueado
              ? const LoginScreen()
              : Consumer<PosController>(
                  builder: (context, controller, _) {
                    final forzarDev = _forzarCargaDev && !esProduccion;
                    final mostrarCarga =
                        forzarDev ||
                        controller.estaCargando ||
                        !_animacionCargaLista;

                    if (mostrarCarga) {
                      return PantallaCarga(
                        datosListos: !controller.estaCargando,
                        modoDev: forzarDev,
                        onTerminado: () {
                          if (mounted && !_animacionCargaLista) {
                            setState(() => _animacionCargaLista = true);
                          }
                        },
                      );
                    }
                    return const Shell();
                  },
                ),
        );
      },
    );
  }
}

class Raiz extends StatelessWidget {
  const Raiz({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, _) {
        final logueado =
            (!_forzarLoginDev || esProduccion) &&
            Supabase.instance.client.auth.currentSession != null;
        if (!logueado) return const TamalesApp(logueado: false);
        return ChangeNotifierProvider(
          create: (_) => PosController(),
          child: const TamalesApp(logueado: true),
        );
      },
    );
  }
}

class Shell extends StatefulWidget {
  /// Crea una instancia de [Shell].
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  /// Índice de la pestaña actualmente visible (`0` Negocio, `1` Pedido, `2` Resumen).
  int _i = 0;

  /// Abre un diálogo modal para editar las tarifas vigentes de público y tienda.
  Future<void> _ajustes() async {
    final controller = context.read<PosController>();
    final actuales = controller.precios;

    final puercoPubCtrl = TextEditingController(
      text: actuales.puercoPublico.toStringAsFixed(2),
    );
    final puercoTndCtrl = TextEditingController(
      text: actuales.puercoTienda.toStringAsFixed(2),
    );
    final elotePubCtrl = TextEditingController(
      text: actuales.elotePublico.toStringAsFixed(2),
    );
    final eloteTndCtrl = TextEditingController(
      text: actuales.eloteTienda.toStringAsFixed(2),
    );

    final guardar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ajustes'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _campoPrecio(puercoPubCtrl, 'Puerco · Público (\$)'),
              const SizedBox(height: 10),
              _campoPrecio(puercoTndCtrl, 'Puerco · Tienda (\$)'),
              const SizedBox(height: 10),
              _campoPrecio(elotePubCtrl, 'Elote · Público (\$)'),
              const SizedBox(height: 10),
              _campoPrecio(eloteTndCtrl, 'Elote · Tienda (\$)'),
              const SizedBox(height: 16),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: temaActual,
                builder: (_, modo, _) {
                  final oscuro = modo == ThemeMode.dark;
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Modo oscuro',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              oscuro ? 'Activado' : 'Desactivado',
                              style: Theme.of(ctx).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      SwitchTema(esOscuro: oscuro, onChanged: alternarTema),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<double>(
                valueListenable: FeedbackService.volumen,
                builder: (_, vol, _) {
                  final silenciado = vol <= 0.0;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            silenciado
                                ? Icons.volume_off_outlined
                                : Icons.volume_up_outlined,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Efectos de sonido',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          Text(
                            silenciado
                                ? 'Silenciado'
                                : '${(vol * 100).round()}%',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      Slider(
                        value: vol,
                        min: 0.0,
                        max: 1.0,
                        divisions: 10,
                        onChanged: (v) => FeedbackService.cambiarVolumen(v),
                        onChangeEnd: (v) {
                          if (v > 0) FeedbackService.exito();
                        },
                      ),
                    ],
                  );
                },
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (guardar == true) {
      controller.actualizarPrecios(
        ConfiguracionPrecios(
          puercoPublico:
              double.tryParse(puercoPubCtrl.text) ?? actuales.puercoPublico,
          puercoTienda:
              double.tryParse(puercoTndCtrl.text) ?? actuales.puercoTienda,
          elotePublico:
              double.tryParse(elotePubCtrl.text) ?? actuales.elotePublico,
          eloteTienda:
              double.tryParse(eloteTndCtrl.text) ?? actuales.eloteTienda,
        ),
      );
    }

    puercoPubCtrl.dispose();
    puercoTndCtrl.dispose();
    elotePubCtrl.dispose();
    eloteTndCtrl.dispose();
  }

  /// Construye un campo numérico compacto para capturar precios unitarios.
  Widget _campoPrecio(TextEditingController ctrl, String etiqueta) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: etiqueta,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final error = context.watch<PosController>().errorConexion;
    final fechaHoy = DateFormat('dd/MM/yy', 'es_MX').format(DateTime.now());

    return Scaffold(
      backgroundColor: c.fondo,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: esProduccion ? null : c.alertaSuave,
              centerTitle: true,
              leadingWidth: 96,
              leading: Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    fechaHoy,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.tintaSuave,
                    ),
                  ),
                ),
              ),
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvgPicture.asset(
                    esOscuro
                        ? 'assets/brand/fogon_wordmark_crema.svg'
                        : 'assets/brand/fogon_wordmark.svg',
                    height: 34,
                  ),
                  if (!esProduccion) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: c.alerta,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'DEV',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: c.sobreFuerte,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Ajustes',
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: _ajustes,
                ),
                IconButton(
                  tooltip: 'Cerrar sesión',
                  icon: const Icon(Icons.logout),
                  onPressed: () => Supabase.instance.client.auth.signOut(),
                ),
              ],
            ),
            body: Column(
              children: [
                if (error != null)
                  MaterialBanner(
                    content: Text(error),
                    actions: [
                      TextButton(
                        onPressed: () =>
                            context.read<PosController>().inicializar(),
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                Expanded(
                  child: IndexedStack(
                    index: _i,
                    children: const [
                      OperacionScreen(),
                      TomarPedidoScreen(),
                      ResumenScreen(),
                    ],
                  ),
                ),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _i,
              onDestinationSelected: (v) {
                if (v != _i) FeedbackService.toque();
                setState(() => _i = v);
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.local_fire_department_outlined),
                  selectedIcon: Icon(Icons.local_fire_department),
                  label: 'Negocio',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long),
                  label: 'Pedido',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart),
                  label: 'Resumen',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _pedirPermisoNotificaciones(),
    );
  }

  /// Pide permiso para notificaciones (Android 13+) y avisa si fue rechazado.
  Future<void> _pedirPermisoNotificaciones() async {
    final concedido = await NotificacionesService.instance.pedirPermisos();
    if (!concedido && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Activa las notificaciones de la app en los ajustes del teléfono '
            'para recibir avisos de ollas y pedidos.',
          ),
        ),
      );
    }
  }
}
