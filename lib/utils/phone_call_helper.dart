import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_snackbar.dart';

/// Self-contained utility for launching the device's native Phone/Dialer app
/// cleanly without requiring dangerous runtime permissions.
class PhoneCallHelper {
  const PhoneCallHelper._();

  /// Trims whitespace and removes separators (`spaces`, `-`, `(`, `)`) while
  /// keeping digits and an optional leading `+`. Returns `null` if invalid.
  static String? sanitizePhone(String? rawPhone) {
    if (rawPhone == null) return null;
    final trimmed = rawPhone.trim();
    if (trimmed.isEmpty) return null;

    final hasLeadingPlus = trimmed.startsWith('+');
    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.length < 7 || digitsOnly.length > 15) {
      return null;
    }

    return hasLeadingPlus ? '+$digitsOnly' : digitsOnly;
  }

  /// Opens the native Phone/Dialer pre-filled with [rawPhone]. Shows a safe
  /// user-friendly snackbar if the number is missing, blank, or invalid.
  static Future<void> callNumber(BuildContext context, String? rawPhone) async {
    final cleaned = sanitizePhone(rawPhone);
    if (cleaned == null) {
      if (context.mounted) {
        AppSnackBar.showInfo(context, 'Phone number not available');
      }
      return;
    }

    final uri = Uri(scheme: 'tel', path: cleaned);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        AppSnackBar.showError(context, 'Unable to open phone dialer');
      }
    } catch (_) {
      if (context.mounted) {
        AppSnackBar.showError(context, 'Unable to open phone dialer');
      }
    }
  }
}
