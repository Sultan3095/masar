import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'state.dart';
import 'theme.dart';

/// Fingerprint / device-unlock helpers. Fully local to the phone: works offline,
/// uses the phone's own enrolled fingerprint (device PIN is the fallback).
class BioAuth {
  static final _auth = LocalAuthentication();

  /// True when the phone can authenticate (fingerprint enrolled, or a device lock exists).
  static Future<bool> available() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      final types = await _auth.getAvailableBiometrics();
      return types.isNotEmpty || await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true),
      );
    } catch (_) {
      return false;
    }
  }
}

/// Full-screen lock shown while the fingerprint lock is on and the app is not yet unlocked.
class LockScreen extends StatelessWidget {
  final VoidCallback onUnlock;
  const LockScreen({super.key, required this.onUnlock});

  @override
  Widget build(BuildContext c) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.fingerprint_rounded, color: C.teal, size: 84),
                const SizedBox(height: 18),
                Text(S.t('bio_unlock'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                const SizedBox(height: 18),
                BigButton(S.t('bio_unlock_btn'), Icons.lock_open_rounded, C.teal, onTap: onUnlock),
              ]),
            ),
          ),
        ),
      );
}
