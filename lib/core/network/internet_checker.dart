import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

class InternetChecker {
  const InternetChecker();

  static const Duration lookupTimeout = Duration(seconds: 3);
  static const String probeHost = 'google.com';

  Future<bool> hasInternet() async {
    if (kIsWeb) return true;

    try {
      final addresses = await InternetAddress.lookup(probeHost)
          .timeout(lookupTimeout);
      return addresses.isNotEmpty && addresses.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
