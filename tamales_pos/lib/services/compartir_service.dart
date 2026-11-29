import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Comparte o exporta una imagen PNG según la plataforma donde corre la app.
///
/// * **Web:** usa la API nativa de compartir del navegador; si no existe (por
///   ejemplo en Firefox de escritorio), `share_plus` descarga el archivo.
/// * **Android / iOS:** abre la hoja nativa de compartir.
/// * **Windows / Linux / macOS:** guarda el PNG en la carpeta de Descargas
///   (Linux no soporta compartir archivos y el diálogo de Windows 11 es poco
///   fiable). En Windows además abre el Explorador con el archivo seleccionado.
///
/// Devuelve un mensaje para mostrar al usuario cuando la acción termina sin
/// abrir una hoja de compartir (guardado en escritorio), o `null` si no hace
/// falta avisar nada.
///
/// [origen] es el rectángulo del botón que disparó la acción; iPad lo usa
/// para anclar la hoja de compartir.
Future<String?> compartirPng({
  required Uint8List bytes,
  required String nombreArchivo,
  String? titulo,
  Rect? origen,
}) async {
  if (kIsWeb) {
    await SharePlus.instance.share(
      ShareParams(
        title: titulo,
        files: [
          XFile.fromData(bytes, mimeType: 'image/png', name: nombreArchivo),
        ],
        // XFile.fromData ignora `name` en la mayoría de plataformas.
        fileNameOverrides: [nombreArchivo],
      ),
    );
    return null;
  }

  switch (defaultTargetPlatform) {
    case TargetPlatform.windows:
    case TargetPlatform.linux:
    case TargetPlatform.macOS:
      return _guardarEnDescargas(bytes, nombreArchivo);
    case TargetPlatform.android:
    case TargetPlatform.iOS:
    case TargetPlatform.fuchsia:
      final dir = await getTemporaryDirectory();
      final archivo = File('${dir.path}/$nombreArchivo');
      await archivo.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          title: titulo,
          files: [XFile(archivo.path, mimeType: 'image/png')],
          sharePositionOrigin: origen,
        ),
      );
      return null;
  }
}

/// Guarda [bytes] en Descargas (o en Documentos si no existe) y devuelve el
/// mensaje de confirmación.
Future<String> _guardarEnDescargas(Uint8List bytes, String nombre) async {
  final carpeta =
      await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  final archivo = File('${carpeta.path}${Platform.pathSeparator}$nombre');
  await archivo.writeAsBytes(bytes, flush: true);

  if (defaultTargetPlatform == TargetPlatform.windows) {
    // Abre el Explorador con el ticket ya seleccionado.
    await Process.run('explorer.exe', ['/select,', archivo.path]);
  }
  return 'Ticket guardado en ${carpeta.path}: $nombre';
}
