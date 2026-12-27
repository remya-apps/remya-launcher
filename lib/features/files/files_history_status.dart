part of 'files_settings.dart';

const _providerRepositories = {
  'memy': 'https://github.com/andrewferrier/memy#installation',
  'zoxide': 'https://github.com/ajeetdsouza/zoxide#installation',
};

class _HistoryStatusRow extends StatelessWidget {
  const _HistoryStatusRow({
    required this.id,
    required this.title,
    required this.status,
    required this.busy,
  });

  final String id;
  final String title;
  final _ProviderStatus? status;
  final bool busy;

  static Future<void> _openRepository(BuildContext context, String url) async {
    try {
      final result = await Process.run('xdg-open', [url]);
      if (result.exitCode == 0) return;
    } on ProcessException {
      // The desktop opener may be unavailable.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.unableToOpenTheRepository)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = this.status;
    if (status == null) {
      return SettingRow(
        id: id,
        label: SettingLabel(title),
        control: Text(busy ? l10n.checking : l10n.unavailable),
      );
    }
    final selected = _providerLabel(status.selected);
    final effective = _providerLabel(status.effective);
    final summary = l10n.providerSummary(
      selected: selected,
      effective: effective,
    );
    final (badge, badgeColor, detail) = switch ((
      status.health,
      status.reason,
    )) {
      ('disabled', 'history_disabled') => (
        l10n.historyIsOff,
        colors.onSurfaceVariant,
        summary,
      ),
      ('disabled', 'consent_required') => (
        l10n.externalOff,
        colors.onSurfaceVariant,
        l10n.summaryExternalOff(summary: summary),
      ),
      ('disabled', _) => (l10n.disabled, colors.onSurfaceVariant, summary),
      ('ready', _) => (l10n.ready, colors.primary, summary),
      ('available', _) => (
        l10n.available,
        colors.primary,
        l10n.summaryReady(summary: summary),
      ),
      ('unavailable', final reason) => (
        l10n.unavailable,
        colors.error,
        '$summary ${_describeStatusReason(reason)}.',
      ),
      (final health, _) => (health, colors.onSurfaceVariant, summary),
    };
    final repository = status.health == 'unavailable'
        ? _providerRepositories[status.selected]
        : null;
    final statusText = Text(
      badge,
      style: theme.textTheme.bodyMedium?.copyWith(color: badgeColor),
    );
    return SettingRow(
      id: id,
      label: SettingLabel(title, description: detail),
      control: repository == null
          ? statusText
          : Column(
              mainAxisSize: .min,
              crossAxisAlignment: .end,
              spacing: 6,
              children: [
                statusText,
                SettingsButton(
                  label: l10n.providerOnGitHub(provider: selected),
                  icon: const Icon(Icons.open_in_new_rounded),
                  onPressed: () => _openRepository(context, repository),
                ),
              ],
            ),
    );
  }
}

String _providerLabel(String provider) => switch (provider) {
  'memy' => 'Memy',
  'zoxide' => 'Zoxide',
  'xbel' => 'XBEL',
  'none' => l10n.none,
  _ => provider,
};

String _describeStatusReason(String reason) => switch (reason) {
  'history_disabled' => l10n.historyIsOff,
  'consent_required' => l10n.externalProvidersAreOff,
  'invalid_xbel' => l10n.localXbelFileIsUnreadable,
  'not_installed' => l10n.providerIsNotInstalled,
  'spawn_failed' => l10n.providerCouldNotStart,
  'unsupported_version' => l10n.unsupportedProviderVersion,
  'timeout' => l10n.providerTimedOut,
  'output_too_large' => l10n.providerOutputExceededLimit,
  'provider_error' => l10n.providerReturnedAnError,
  'invalid_output' => l10n.providerReturnedInvalidOutput,
  '' => l10n.providerIsUnavailable,
  _ => reason,
};
