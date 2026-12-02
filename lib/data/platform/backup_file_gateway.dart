import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';

/// Saves and opens backup files through the system file dialogs.
class BackupFileGateway {
  /// Lets the user choose where to save [content]. False when cancelled.
  Future<bool> save({required String fileName, required String content}) async {
    final path = await FilePicker.platform.saveFile(
      fileName: fileName,
      bytes: utf8.encode(content),
    );
    return path != null;
  }

  /// Lets the user pick a backup file and returns its text, or null when
  /// cancelled.
  Future<String?> pick() async {
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    if (file.bytes != null) return utf8.decode(file.bytes!);
    if (file.path != null) return File(file.path!).readAsString();
    return null;
  }
}
