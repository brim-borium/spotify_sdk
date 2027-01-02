import 'dart:io';

import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

/// Selects the best matching local computer [SpotifyDevice] from [devices],
/// preferring a `Computer` device whose name contains [localHostname] (or
/// `Platform.localHostname` when omitted).
///
/// Throws a [SpotifyConnectionException] with
/// `code: 'switchToLocalDeviceError'` when no `Computer` device with a
/// non-empty ID is available.
SpotifyDevice selectLocalDesktopDevice(
  List<SpotifyDevice> devices, {
  String? localHostname,
}) {
  final hostname = (localHostname ?? _safeLocalHostname()).toLowerCase();

  SpotifyDevice? computerMatch;
  SpotifyDevice? hostnameComputerMatch;
  for (final device in devices) {
    final id = device.id?.trim() ?? '';
    if (id.isEmpty) {
      continue;
    }
    if (device.type.toLowerCase() == 'computer') {
      computerMatch ??= device;
      if (hostname.isNotEmpty && device.name.toLowerCase().contains(hostname)) {
        hostnameComputerMatch = device;
        break;
      }
    }
  }

  final target = hostnameComputerMatch ?? computerMatch;
  if (target == null || target.id == null) {
    throw const SpotifyConnectionException(
      'No local computer Spotify Connect device found. Open Spotify on this '
      'desktop or call transferPlayback() with getAvailableDevices().',
      code: 'switchToLocalDeviceError',
    );
  }

  return target;
}

String _safeLocalHostname() {
  try {
    return Platform.localHostname;
  } on Object {
    return '';
  }
}
