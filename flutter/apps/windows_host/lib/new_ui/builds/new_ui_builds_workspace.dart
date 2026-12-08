import 'package:flutter/material.dart';

import '../theme/new_ui_tokens.dart';

/// Full-bleed dual-pane for new-UI Builds — no page-frame max-width / soft zones.
///
/// Legacy [LibraryWorkspace] centers a capped frame and pads soft Neon zones;
/// that left empty bands beside the card grid vs the mockup.
class NewUiBuildsWorkspace extends StatelessWidget {
  const NewUiBuildsWorkspace({
    super.key,
    required this.rail,
    required this.detail,
  });

  final Widget rail;
  final Widget detail;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Row(
      key: const Key('new_ui_builds_workspace'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: NewUiTokens.buildsRailWidth,
          child: ColoredBox(color: tokens.panel, child: rail),
        ),
        ColoredBox(
          color: tokens.hairlineStrong,
          child: const SizedBox(width: 1, height: double.infinity),
        ),
        Expanded(
          child: ColoredBox(color: tokens.panel, child: detail),
        ),
      ],
    );
  }
}
