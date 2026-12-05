import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Loads mockup fonts: SDK Roboto/MaterialIcons + host-bundled Neon faces
/// (Inter / JetBrains Mono / Orbitron) already in assets — no downloads.
Future<void> loadRedesignMockupFonts() async {
  final materialFonts = _materialFontsDir();
  await _loadFace('Roboto', File('$materialFonts/Roboto-Regular.ttf'));
  await _loadFace('Roboto', File('$materialFonts/Roboto-Medium.ttf'));
  await _loadFace('Roboto', File('$materialFonts/Roboto-Bold.ttf'));
  await _loadFace(
    'MaterialIcons',
    File('$materialFonts/MaterialIcons-Regular.otf'),
  );

  final hostFonts = _hostGoogleFontsDir();
  if (hostFonts != null) {
    await _loadFace('Inter', File('$hostFonts/Inter-Regular.ttf'));
    await _loadFace('Inter', File('$hostFonts/Inter-Medium.ttf'));
    await _loadFace(
      'JetBrainsMono',
      File('$hostFonts/JetBrainsMono-Regular.ttf'),
    );
    await _loadFace('Orbitron', File('$hostFonts/Orbitron-Medium.ttf'));
    await _loadFace('Orbitron', File('$hostFonts/Orbitron-SemiBold.ttf'));
  }
}

String _materialFontsDir() {
  final env = Platform.environment['FLUTTER_ROOT'];
  final candidates = <String>[
    if (env != null && env.isNotEmpty)
      '$env/bin/cache/artifacts/material_fonts',
    '/opt/flutter/bin/cache/artifacts/material_fonts',
    '${File(Platform.resolvedExecutable).parent.parent.path}'
        '/cache/artifacts/material_fonts',
  ];
  for (final path in candidates) {
    if (Directory(path).existsSync()) return path;
  }
  throw StateError(
    'material_fonts not found; set FLUTTER_ROOT or install Flutter SDK fonts',
  );
}

/// Host-bundled google_fonts under windows_host/assets (already in repo).
String? _hostGoogleFontsDir() {
  final candidates = <String>[
    '${Directory.current.path}/assets/google_fonts',
    '${Directory.current.path}/../../apps/windows_host/assets/google_fonts',
  ];
  for (final path in candidates) {
    if (Directory(path).existsSync()) return path;
  }
  return null;
}

Future<void> _loadFace(String family, File file) async {
  if (!file.existsSync()) {
    throw StateError('Missing font file: ${file.path}');
  }
  final bytes = await file.readAsBytes();
  final data = ByteData.view(Uint8List.fromList(bytes).buffer);
  final loader = FontLoader(family)..addFont(Future<ByteData>.value(data));
  await loader.load();
}
