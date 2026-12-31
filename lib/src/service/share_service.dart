import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Native Android share, clipboard, file import, and external URL helpers.
abstract final class ShareService {
  static Future<void> copyText(
    BuildContext context,
    String text, {
    String message = 'Copied to clipboard',
    bool haptics = true,
  }) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (haptics) {
      await HapticFeedback.lightImpact();
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(milliseconds: 1600),
          ),
        );
    }
  }

  static Future<void> shareJsonFile({
    required String filename,
    required String content,
    String? subject,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final safeName = p.basename(filename);
    final file = File(p.join(tempDir.path, safeName));
    await file.writeAsString(content);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: subject ?? safeName,
        title: safeName,
      ),
    );
  }

  static Future<String?> pickJsonBackupText() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Import Vaibhav Games backup',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (files.isEmpty) return null;
    final picked = files.first;
    final path = picked.path;
    if (path != null && File(path).existsSync()) {
      return File(path).readAsString();
    }
    final bytes = await picked.readAsBytes();
    if (bytes.isNotEmpty) {
      return utf8.decode(bytes, allowMalformed: true);
    }
    return null;
  }

  static Future<void> openExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
