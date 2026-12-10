import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';

/// Test / golden override for [NewUiBungieIcon] image resolution.
///
/// Production builds omit this scope: icons resolve through
/// [BungieContentIcon] (packaged bungie-content assets → bungie.net CDN →
/// fallback). Tests wrap the tree to inject a synthetic [ImageProvider] so
/// goldens show a real decoded image without network.
class NewUiIconOverrideScope extends InheritedWidget {
  const NewUiIconOverrideScope({
    super.key,
    required this.providerForPath,
    required super.child,
  });

  /// Returns a non-null provider when [pathOrUrl] should render a synthetic
  /// image in tests. Return null to fall through to [BungieContentIcon].
  final ImageProvider? Function(String pathOrUrl) providerForPath;

  static NewUiIconOverrideScope? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<NewUiIconOverrideScope>();
  }

  @override
  bool updateShouldNotify(NewUiIconOverrideScope oldWidget) =>
      providerForPath != oldWidget.providerForPath;
}

/// Bungie CDN / packaged-content icon for new-UI chrome.
///
/// Runtime source (no override scope):
/// 1. Offline package asset when the CDN basename ships under
///    `destiny2_ui_flutter` `assets/bungie-content/icons/`
/// 2. `https://www.bungie.net` + relative manifest `displayProperties.icon`
/// 3. [fallback] (letter / empty) only when unresolved
///
/// Paths themselves come from OfflineCatalog / DIM cache
/// (`CatalogItem.icon`, plug descriptions) — never invented in UI.
class NewUiBungieIcon extends StatelessWidget {
  const NewUiBungieIcon({
    super.key,
    required this.pathOrUrl,
    this.size = 16,
    this.semanticLabel,
    this.fallback,
  });

  final String? pathOrUrl;
  final double size;
  final String? semanticLabel;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final path = pathOrUrl?.trim();
    if (path == null || path.isEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: fallback,
      );
    }

    final override = NewUiIconOverrideScope.maybeOf(context);
    final provider = override?.providerForPath(path);
    if (provider != null) {
      final image = Image(
        image: provider,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) =>
            fallback ?? SizedBox(width: size, height: size),
      );
      final boxed = SizedBox(
        width: size,
        height: size,
        child: ExcludeSemantics(child: image),
      );
      final label = semanticLabel?.trim();
      if (label == null || label.isEmpty) return boxed;
      return Semantics(label: label, image: true, child: boxed);
    }

    return BungieContentIcon(
      pathOrUrl: path,
      size: size,
      semanticLabel: semanticLabel,
      fallback: fallback,
    );
  }
}
