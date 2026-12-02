import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<String> persistPhotoImpl(XFile file, {String prefix = 'body'}) async {
  try {
    final appDir = await getApplicationDocumentsDirectory();
    final checkInDir = Directory(p.join(appDir.path, 'weekly_checkins'));
    if (!await checkInDir.exists()) {
      await checkInDir.create(recursive: true);
    }

    final ext = p.extension(file.path).isNotEmpty ? p.extension(file.path) : '.jpg';
    final fileName = '${prefix}_${DateTime.now().millisecondsSinceEpoch}$ext';
    final destPath = p.join(checkInDir.path, fileName);

    final bytes = await file.readAsBytes();
    final savedFile = File(destPath);
    await savedFile.writeAsBytes(bytes, flush: true);
    return savedFile.path;
  } catch (_) {
    // Fallback to original path in environments without path_provider (e.g. tests)
    return file.path;
  }
}

Widget buildPhotoWidgetImpl(
  String path, {
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
}) {
  if (path.startsWith('data:image')) {
    final commaIdx = path.indexOf(',');
    if (commaIdx != -1) {
      final bytes = base64Decode(path.substring(commaIdx + 1));
      return Image.memory(
        bytes,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, _, _) => _fallbackBox(width, height),
      );
    }
  }

  final file = File(path);
  return Image.file(
    file,
    fit: fit,
    width: width,
    height: height,
    errorBuilder: (_, _, _) => _fallbackBox(width, height),
  );
}

Widget _fallbackBox(double? width, double? height) {
  return Container(
    width: width,
    height: height,
    color: const Color(0xFF1A1D24),
    child: const Center(
      child: Icon(Icons.photo_camera_outlined, color: Color(0xFF64748B)),
    ),
  );
}
