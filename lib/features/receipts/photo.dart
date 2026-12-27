import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../backup/backup.dart' show cleanPickedFiles;

/// A photo given to the next page. Never the bytes alone: the router writes out
/// what it can on every change of page, and that would be the whole photo.
typedef PagePhoto = ({Uint8List jpeg});

/// Asks the phone for a photo. Null when the owner comes back without one.
/// Replaced in tests, which have no camera.
final pickPhotoProvider = Provider<Future<Uint8List?> Function(ImageSource)>(
  (_) => _pick,
);

Future<Uint8List?> _pick(ImageSource from) async {
  try {
    // Not resized here: the picker would copy the location along.
    final photo = await ImagePicker().pickImage(source: from);
    return await photo?.readAsBytes();
  } finally {
    await cleanPickedFiles(await getTemporaryDirectory());
  }
}

/// Upright, whatever the way the phone was held, and never above 12 million
/// points: a photo of 50 million would fill the memory.
Future<ui.Image> decodePhoto(Uint8List photo) async {
  const most = 12e6;
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(photo),
    getTargetSize: (width, height) {
      final scale = min(1.0, sqrt(most / (width * height)));
      return ui.TargetImageSize(
        width: max(1, (width * scale).round()),
        height: max(1, (height * scale).round()),
      );
    },
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

/// The chosen [part] of a photo, from 0 to 1, as a small JPEG. It is drawn
/// again, so nothing hidden in the photo follows: no place, date or phone.
Future<Uint8List> cutPhoto(ui.Image photo, Rect part) async {
  // In surface and not in length, or a long receipt would be too narrow to read.
  const most = 2e6;
  final from = Rect.fromLTRB(
    part.left * photo.width,
    part.top * photo.height,
    part.right * photo.width,
    part.bottom * photo.height,
  );
  final scale = min(1.0, sqrt(most / (from.width * from.height)));
  final width = max(1, (from.width * scale).round());
  final height = max(1, (from.height * scale).round());
  final recorder = ui.PictureRecorder();
  final to = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  Canvas(recorder)
    ..drawRect(to, Paint()..color = Colors.white)
    ..drawImageRect(
      photo,
      from,
      to,
      Paint()..filterQuality = FilterQuality.medium,
    );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final pixels = await image.toByteData();
  image.dispose();
  return _encode(pixels!.buffer, width, height);
}

// Alone in its function, so that only the pixels go to the isolate.
Future<Uint8List> _encode(ByteBuffer pixels, int width, int height) =>
    Isolate.run(
      () => img.encodeJpg(
        img.Image.fromBytes(
          width: width,
          height: height,
          bytes: pixels,
          numChannels: 4,
        ),
        quality: 75,
      ),
    );

/// The photo of a receipt above its form. Opens it on the whole screen.
class ReceiptPhoto extends StatelessWidget {
  const ReceiptPhoto(this.photo, {super.key});
  final Uint8List photo;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Semantics(
      button: true,
      image: true,
      label: t.receiptPhoto,
      child: Material(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => _WholePhoto(photo),
              fullscreenDialog: true,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Image.memory(photo, height: 208, excludeFromSemantics: true),
          ),
        ),
      ),
    );
  }
}

class _WholePhoto extends StatelessWidget {
  const _WholePhoto(this.photo);
  final Uint8List photo;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: PageHeader(t.receiptPhoto, back: true),
            ),
            Expanded(
              child: InteractiveViewer(
                maxScale: 6,
                child: Center(
                  child: Image.memory(photo, excludeFromSemantics: true),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
