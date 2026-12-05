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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Unable to open the repository.')),
    );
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
        control: Text(busy ? 'Checking…' : 'Unavailable'),
      );
    }
    final selected = _providerLabel(status.selected);
    final effective = _providerLabel(status.effective);
    final summary = 'Selected: $selected. Effective: $effective.';
    final (badge, badgeColor, detail) = switch ((
      status.health,
      status.reason,
    )) {
      ('disabled', 'history_disabled') => (
        'History is off',
        colors.onSurfaceVariant,
        summary,
      ),
      ('disabled', 'consent_required') => (
        'External off',
        colors.onSurfaceVariant,
        '$summary External providers are off.',
      ),
      ('disabled', _) => ('Disabled', colors.onSurfaceVariant, summary),
      ('ready', _) => ('Ready', colors.primary, summary),
      ('available', _) => (
        'Available',
        colors.primary,
        '$summary Ready to query on refresh.',
      ),
      ('unavailable', final reason) => (
        'Unavailable',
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
                  label: '$selected on GitHub',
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
  'none' => 'None',
  _ => provider,
};

String _describeStatusReason(String reason) => switch (reason) {
  'history_disabled' => 'History is off',
  'consent_required' => 'External providers are off',
  'invalid_xbel' => 'Local XBEL file is unreadable',
  'not_installed' => 'Provider is not installed',
  'spawn_failed' => 'Provider could not start',
  'unsupported_version' => 'Unsupported provider version',
  'timeout' => 'Provider timed out',
  'output_too_large' => 'Provider output exceeded limit',
  'provider_error' => 'Provider returned an error',
  'invalid_output' => 'Provider returned invalid output',
  '' => 'Provider is unavailable',
  _ => reason,
};
