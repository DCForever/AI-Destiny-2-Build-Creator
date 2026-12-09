import 'package:flutter/material.dart';

import '../../auth/windows_oauth_session.dart';
import '../theme/new_ui_tokens.dart';

/// New-UI Bungie account panel: Sign in primary, Sign out separate.
///
/// Calls [WindowsOAuthSession.signIn] / [WindowsOAuthSession.signOut] only.
/// Does not edit `oauth_account_card.dart` and never shows credential fields.
class NewUiAccountPanel extends StatelessWidget {
  const NewUiAccountPanel({super.key, required this.session});

  final WindowsOAuthSession session;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final signedIn = session.isSignedIn;
        final busy = session.status == OAuthSessionStatus.signingIn;
        final configured = session.isConfigured;
        final error = session.errorMessage;

        return NewUiSettingsCard(
          key: const Key('new_ui_account_panel'),
          title: 'BUNGIE ACCOUNT',
          trailing: NewUiSettingsStatusBadge(
            label: signedIn ? 'Signed in' : 'Not signed in',
            ok: signedIn,
            warn: !signedIn,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                signedIn
                    ? 'Signed in with Bungie. Inventory sync and loadouts use '
                        'this session. The app never dismantles or deletes '
                        'anything.'
                    : 'Sign in with Bungie to sync inventory and loadouts. '
                        'The app never dismantles or deletes anything.',
                style: TextStyle(
                  color: tokens.muted,
                  fontSize: 12.5,
                  height: 1.3,
                ),
              ),
              if (error != null && error.isNotEmpty) ...[
                const SizedBox(height: NewUiTokens.spaceSm),
                Text(
                  error,
                  key: const Key('new_ui_oauth_error'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: NewUiTokens.spaceMd),
              Row(
                children: [
                  FilledButton.icon(
                    key: const Key('oauth_sign_in'),
                    onPressed: (!configured || busy || signedIn)
                        ? null
                        : () async {
                            await session.signIn();
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: tokens.signal,
                      foregroundColor: tokens.panel,
                      disabledBackgroundColor: tokens.hairlineStrong,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    icon: const Icon(Icons.vpn_key_outlined, size: 16),
                    label: Text(busy ? 'Signing in…' : 'Sign in to Bungie'),
                  ),
                  const SizedBox(width: NewUiTokens.spaceSm),
                  OutlinedButton(
                    key: const Key('oauth_sign_out'),
                    onPressed:
                        signedIn && !busy ? () => session.signOut() : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: tokens.foreground,
                      side: BorderSide(color: tokens.hairlineStrong),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    child: const Text('Sign out'),
                  ),
                ],
              ),
              const SizedBox(height: NewUiTokens.spaceMd),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: tokens.panel,
                  border: Border.all(color: tokens.hairline),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(NewUiTokens.spaceMd),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 16,
                        color: tokens.signal,
                      ),
                      const SizedBox(width: NewUiTokens.spaceSm),
                      Expanded(
                        child: Text(
                          'Secrets and tokens stay on this PC. This screen '
                          'never displays them.',
                          key: const Key('new_ui_secrets_notice'),
                          style: TextStyle(
                            color: tokens.muted,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Shared card chrome for new-UI Settings panels.
class NewUiSettingsCard extends StatelessWidget {
  const NewUiSettingsCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Material(
      color: tokens.panelRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: tokens.hairlineStrong),
      ),
      child: Padding(
        padding: const EdgeInsets.all(NewUiTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: tokens.muted,
                      fontSize: 11,
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: NewUiTokens.spaceMd),
            child,
          ],
        ),
      ),
    );
  }
}

/// Status badge for Settings cards (ok / warn / muted).
class NewUiSettingsStatusBadge extends StatelessWidget {
  const NewUiSettingsStatusBadge({
    super.key,
    required this.label,
    this.ok = false,
    this.warn = false,
  });

  final String label;
  final bool ok;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final color = ok
        ? const Color(0xFF3D9A5F)
        : warn
            ? const Color(0xFFC9A227)
            : NewUiTokens.of(context).muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
