/// Synthetic icon ImageProviders for new-UI goldens / widget tests.
///
/// Bright solid PNGs decoded once up front (no network) so every tile with a
/// resolved path shows a real [RawImage] instead of an empty reserved box.
///
/// Official element glyph paths ([kElementOfficial]) use the packaged
/// bungie-content PNG (decoded sync) so seal / subclass chips keep the real
/// Arc/Solar/… art under [NewUiIconOverrideScope] instead of a blank
/// AssetImage race or a solid palette square.
library;

import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_windows_host/new_ui/widgets/new_ui_bungie_icon.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

/// 24×24 cyan PNG (base64).
const _kCyanPngB64 =
    'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAJElEQVR42mNguPP/P03xqAWjFoxaMGrBqAWjFoxaMGrB0LAAAHiOatuigFCdAAAAAElFTkSuQmCC';

/// 24×24 gold PNG.
const _kGoldPngB64 =
    'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAJUlEQVR42mP4f0LjPy0xw6gFoxaMWjBqwagFoxaMWjBqwdCwAABYzZfbMP4g1gAAAABJRU5ErkJggg==';

/// 24×24 magenta PNG.
const _kMagentaPngB64 =
    'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAJUlEQVR42mP473DiPy0xw6gFoxaMWjBqwagFoxaMWjBqwdCwAACiGc3box6pvwAAAABJRU5ErkJggg==';

/// 24×24 lime PNG.
const _kLimePngB64 =
    'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAI0lEQVR42mMI+E9byDBqwagFoxaMWjBqwagFoxaMWjA0LAAAevLjzGDc0BMAAAAASUVORK5CYII=';

/// 24×24 orange PNG.
const _kOrangePngB64 =
    'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAJUlEQVR42mP436Pxn5aYYdSCUQtGLRi1YNSCUQtGLRi1YGhYAAAdUxDbiNXhVgAAAABJRU5ErkJggg==';

/// 24×24 violet PNG.
const _kVioletPngB64 =
    'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAJUlEQVR42mPYkvL/Py0xw6gFoxaMWjBqwagFoxaMWjBqwdCwAABJJvHbKsAv+QAAAABJRU5ErkJggg==';

/// 24×24 white PNG.
const _kWhitePngB64 =
    'iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAAJUlEQVR42mP48OH/f1pihlELRi0YtWDUglELRi0YtWDUgqFhAQBBJrP58hpusgAAAABJRU5ErkJggg==';

final List<Uint8List> _kPngBytes = [
  base64Decode(_kCyanPngB64),
  base64Decode(_kGoldPngB64),
  base64Decode(_kMagentaPngB64),
  base64Decode(_kLimePngB64),
  base64Decode(_kOrangePngB64),
  base64Decode(_kVioletPngB64),
  base64Decode(_kWhitePngB64),
];

List<ui.Image>? _decodedPalette;
Map<String, ImageProvider>? _officialElementProviders;

/// Decode synthetic PNGs + official element package glyphs once
/// (call from test `setUpAll`).
Future<void> loadSyntheticNewUiIcons() async {
  if (_decodedPalette == null) {
    final out = <ui.Image>[];
    for (final bytes in _kPngBytes) {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      out.add(frame.image);
    }
    _decodedPalette = out;
  }
  if (_officialElementProviders != null) return;

  final elements = <String, ImageProvider>{};
  for (final visual in kElementOfficial.values) {
    final path = visual.iconPath.trim();
    if (path.isEmpty || elements.containsKey(path)) continue;
    final asset = bungieContentPackageAsset(path);
    if (asset == null) continue;
    final key = 'packages/$kDestiny2UiFlutterPackage/$asset';
    final data = await rootBundle.load(key);
    final bytes = data.buffer.asUint8List();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    elements[path] = _SyncUiImageProvider(frame.image);
  }
  _officialElementProviders = elements;
}

/// ImageProvider that paints a pre-decoded [ui.Image] synchronously.
class _SyncUiImageProvider extends ImageProvider<_SyncUiImageProvider> {
  const _SyncUiImageProvider(this.image);

  final ui.Image image;

  @override
  Future<_SyncUiImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_SyncUiImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _SyncUiImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return OneFrameImageStreamCompleter(
      SynchronousFuture<ImageInfo>(
        ImageInfo(image: image.clone(), scale: 1),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _SyncUiImageProvider && other.image == image;

  @override
  int get hashCode => image.hashCode;
}

/// Stable ImageProvider for a Bungie path (palette pick by path hash).
ImageProvider syntheticIconProviderForPath(String pathOrUrl) {
  final palette = _decodedPalette;
  assert(
    palette != null,
    'Call loadSyntheticNewUiIcons() in setUpAll before using synthetic icons.',
  );
  final h = pathOrUrl.hashCode.abs();
  return _SyncUiImageProvider(palette![h % palette.length]);
}

/// Wrap [child] so resolved icon paths paint without network.
///
/// Official element CDN paths use the packaged glyph (sync). All other
/// non-empty paths get a synthetic solid PNG. Returning null from the
/// override would fall through to [BungieContentIcon]; this harness never
/// blanks a path that has bytes available.
Widget wrapWithSyntheticNewUiIcons(Widget child) {
  return NewUiIconOverrideScope(
    providerForPath: (path) {
      final t = path.trim();
      if (t.isEmpty) return null;
      final element = _officialElementProviders?[t];
      if (element != null) return element;
      return syntheticIconProviderForPath(t);
    },
    child: child,
  );
}

/// Assert [finder] resolves to a [NewUiBungieIcon] with a decoded [RawImage].
Future<void> expectResolvedIconImage(
  WidgetTester tester,
  Finder finder,
) async {
  expect(finder, findsOneWidget);
  final host = finder.evaluate().single;
  await tester.pump();

  final raw = find.descendant(of: finder, matching: find.byType(RawImage));
  expect(
    raw,
    findsOneWidget,
    reason: 'Expected decoded RawImage under $finder (got empty/fallback).',
  );
  final rawWidget = tester.widget<RawImage>(raw);
  expect(rawWidget.image, isA<ui.Image>());
  expect(rawWidget.image!.width, greaterThan(0));
  expect(rawWidget.image!.height, greaterThan(0));
  expect(
    host.widget,
    anyOf(isA<NewUiBungieIcon>(), isA<BungieContentIcon>(), isA<Image>()),
  );
}
