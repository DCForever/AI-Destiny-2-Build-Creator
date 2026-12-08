import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/new_ui_tokens.dart';
import '../widgets/youtube_video_url.dart';

/// Creator claims (new UI only). Hidden when [claims] is empty. Preserves
/// matrix order — never ranked or reordered. Video opens only allowlisted
/// YouTube https hosts.
class CreatorClaimsSection extends StatelessWidget {
  const CreatorClaimsSection({
    super.key,
    required this.claims,
    this.onOpenVideo,
  });

  final List<CreatorClaim> claims;

  /// Test inject; defaults to [launchUrl] for allowlisted URLs only.
  final Future<void> Function(String url)? onOpenVideo;

  @override
  Widget build(BuildContext context) {
    if (claims.isEmpty) return const SizedBox.shrink();
    final tokens = NewUiTokens.of(context);
    return Column(
      key: const Key('new_ui_creator_claims'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'CREATOR CLAIMS',
          style: TextStyle(
            color: tokens.foreground,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: NewUiTokens.spaceXs),
        for (var i = 0; i < claims.length; i++) ...[
          if (i > 0) const SizedBox(height: NewUiTokens.spaceSm),
          _ClaimCard(
            claim: claims[i],
            index: i,
            onOpenVideo: onOpenVideo,
          ),
        ],
      ],
    );
  }
}

class _ClaimCard extends StatelessWidget {
  const _ClaimCard({
    required this.claim,
    required this.index,
    this.onOpenVideo,
  });

  final CreatorClaim claim;
  final int index;
  final Future<void> Function(String url)? onOpenVideo;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final date = claim.date.trim();
    final activity = claim.activity.trim();
    final quote = claim.quote.trim().isNotEmpty
        ? claim.quote.trim()
        : claim.text.trim();
    final video = claim.videoUrl.trim();
    final videoOk = isAllowedYoutubeVideoUrl(video);

    return Container(
      key: Key('new_ui_creator_claim_$index'),
      padding: const EdgeInsets.all(NewUiTokens.spaceMd),
      decoration: BoxDecoration(
        color: tokens.panelRaised,
        border: Border.all(color: tokens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (date.isNotEmpty || activity.isNotEmpty)
            Text(
              [
                if (date.isNotEmpty) date,
                if (activity.isNotEmpty) activity,
              ].join(' · '),
              key: Key('new_ui_creator_claim_meta_$index'),
              style: TextStyle(
                color: tokens.muted,
                fontSize: 10.5,
              ),
            ),
          if (quote.isNotEmpty) ...[
            const SizedBox(height: NewUiTokens.spaceXs),
            Text(
              quote,
              key: Key('new_ui_creator_claim_quote_$index'),
              style: TextStyle(
                color: tokens.foreground,
                fontSize: 11.5,
                height: 1.25,
              ),
            ),
          ],
          if (videoOk) ...[
            const SizedBox(height: NewUiTokens.spaceXs),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: Key('new_ui_creator_claim_video_$index'),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: tokens.signal,
                ),
                onPressed: () async {
                  final open = onOpenVideo;
                  if (open != null) {
                    await open(video);
                    return;
                  }
                  await launchUrl(
                    Uri.parse(video),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: Text(
                  'Watch video',
                  style: TextStyle(
                    fontFamily:
                        Theme.of(context).textTheme.bodyMedium?.fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0,
                    color: tokens.signal,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
