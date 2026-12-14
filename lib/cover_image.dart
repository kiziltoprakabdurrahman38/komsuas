import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'theme.dart';

Future<String?> pickAndPersistCover(ImageSource source) async {
  try {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (file == null) return null;
    final docs = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(docs.path, 'covers'));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final ext = p.extension(file.path).isEmpty ? '.jpg' : p.extension(file.path);
    final dest = File(p.join(folder.path, 'cover_${DateTime.now().millisecondsSinceEpoch}$ext'));
    await File(file.path).copy(dest.path);
    return dest.path;
  } catch (_) {
    return null;
  }
}

class MealCoverVisual extends StatelessWidget {
  const MealCoverVisual({
    super.key,
    required this.meal,
    this.height = 84,
    this.borderRadius = 16,
    this.child,
  });

  final Meal meal;
  final double height;
  final double borderRadius;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final cover = coverById(meal.coverId);
    final radius = BorderRadius.circular(borderRadius);
    Widget content = child ??
        Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              meal.kindLabel,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        );

    if (meal.hasCustomCover) {
      final file = File(meal.coverPath);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: radius,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(
                  file,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _gradient(cover, content),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black.withValues(alpha: 0.45)],
                    ),
                  ),
                ),
                content,
              ],
            ),
          ),
        );
      }
    }

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: _gradient(cover, content),
      ),
    );
  }

  Widget _gradient(MealCover cover, Widget content) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(cover.colors.first), Color(cover.colors.last)],
        ),
      ),
      child: content,
    );
  }
}

class CoverPreviewBox extends StatelessWidget {
  const CoverPreviewBox({
    super.key,
    required this.coverId,
    this.coverPath,
    this.height = 140,
  });

  final String coverId;
  final String? coverPath;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cover = coverById(coverId);
    final path = coverPath?.trim() ?? '';
    if (path.isNotEmpty) {
      final file = File(path);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.file(
            file,
            height: height,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _fallback(cover),
          ),
        );
      }
    }
    return _fallback(cover);
  }

  Widget _fallback(MealCover cover) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [Color(cover.colors.first), Color(cover.colors.last)],
        ),
      ),
      alignment: Alignment.center,
      child: const Text(
        'Hazır kapak',
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
      ),
    );
  }
}

Future<void> showCoverPickError(BuildContext context) async {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Fotoğraf alınamadı. İzinleri kontrol et veya hazır kapak kullan.'),
      backgroundColor: brandDeep,
    ),
  );
}
