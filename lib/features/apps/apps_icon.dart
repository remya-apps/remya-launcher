import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../launcher/launcher_controls.dart';
import 'apps_client.dart';

/// A themed desktop icon, or a bundled symbol when it cannot load. Neither has
/// a container: apps own their silhouette, while squares, circles and cookies
/// mark files, pages and commands.
class AppsIcon extends StatelessWidget {
  const AppsIcon({this.icon, this.size = 32, super.key});

  AppsIcon.app(LauncherAppEntry app, {double size = 32, Key? key})
    : this(icon: app.icon, size: size, key: key);

  final String? icon;
  final double size;

  static const _window = MethodChannel('top.remya.launcher/window');
  static final _icons = <(String, int), _IconLookup>{};

  @visibleForTesting
  static DateTime Function() debugNow = DateTime.now;

  @override
  Widget build(BuildContext context) {
    final fallback = ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Center(child: LauncherIcon(.apps, size: size * 0.75)),
      ),
    );
    final icon = this.icon;
    if (icon == null || icon.isEmpty) return fallback;
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(
      1,
      256,
    );
    return FutureBuilder<Uint8List?>(
      future: _cachedIcon(icon, pixels),
      builder: (context, snapshot) {
        final bytes = snapshot.connectionState == .done ? snapshot.data : null;
        return bytes == null
            ? fallback
            : Image.memory(
                bytes,
                width: size,
                height: size,
                fit: .contain,
                excludeFromSemantics: true,
                errorBuilder: (context, error, stackTrace) => fallback,
              );
      },
    );
  }

  static Future<Uint8List?> _cachedIcon(String name, int size) {
    final key = (name, size);
    final cached = _icons.remove(key);
    if (cached != null && !cached.expired) {
      _icons[key] = cached;
      return cached.bytes;
    }
    if (_icons.length >= 128) _icons.remove(_icons.keys.first);
    final lookup = _IconLookup(_loadIcon(name, size));
    _icons[key] = lookup;
    return lookup.bytes;
  }

  static Future<Uint8List?> _loadIcon(String name, int size) async {
    try {
      return await _window.invokeMethod<Uint8List>('resolveAppIcon', {
        'name': name,
        'size': size,
      });
    } on Object {
      return null;
    }
  }
}

class _IconLookup {
  _IconLookup(Future<Uint8List?> future) {
    bytes = future.then((value) {
      final resolved = value != null && value.isNotEmpty;
      _expires = AppsIcon.debugNow().add(Duration(seconds: resolved ? 60 : 2));
      return resolved ? value : null;
    });
  }

  late final Future<Uint8List?> bytes;
  DateTime? _expires;

  bool get expired => _expires?.isBefore(AppsIcon.debugNow()) ?? false;
}
