import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Loads Roboto + MaterialIcons from the Flutter SDK cache for mockup renders.
/// No downloads; no new pub dependencies.
Future<void> loadRedesignMockupFonts() async {
  final materialFonts = _materialFontsDir();
  await _loadFace('Roboto', File('$materialFonts/Roboto-Regular.ttf'));
  await _loadFace('Roboto', File('$materialFonts/Roboto-Medium.ttf'));
  await _loadFace('Roboto', File('$materialFonts/Roboto-Bold.ttf'));
  await _loadFace(
    'MaterialIcons',
    File('$materialFonts/MaterialIcons-Regular.otf'),
  );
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

Future<void> _loadFace(String family, File file) async {
  if (!file.existsSync()) {
    throw StateError('Missing font file: ${file.path}');
  }
  final bytes = await file.readAsBytes();
  final data = ByteData.view(Uint8List.fromList(bytes).buffer);
  final loader = FontLoader(family)..addFont(Future<ByteData>.value(data));
  await loader.load();
}
