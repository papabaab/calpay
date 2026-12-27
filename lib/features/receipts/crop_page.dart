import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/providers.dart';
import '../../l10n/app_localizations.dart';
import 'photo.dart';

/// Keeps only the receipt. What is cut off is neither sent nor saved.
class CropPage extends ConsumerStatefulWidget {
  const CropPage(this.original, {super.key});
  final Uint8List original;

  @override
  ConsumerState<CropPage> createState() => _CropPageState();
}

class _CropPageState extends ConsumerState<CropPage> {
  ui.Image? _photo;

  /// From 0 to 1 in both directions. The whole photo at first.
  Rect _part = const Rect.fromLTWH(0, 0, 1, 1);
  bool _failed = false;
  bool _notSaved = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _photo?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      final photo = await decodePhoto(widget.original);
      if (!mounted) return photo.dispose();
      setState(() => _photo = photo);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// The photo is kept as soon as it is chosen: neither a missing connection nor
  /// a lock can lose it any more.
  Future<void> _done(ui.Image photo) async {
    final receipts = ref.read(receiptRepositoryProvider);
    setState(() {
      _busy = true;
      _notSaved = false;
    });
    final Uint8List cut;
    try {
      cut = await cutPhoto(photo, _part);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
      return;
    }
    try {
      final id = await receipts.add(cut);
      // Locked in the meantime: nothing may open over the locked page.
      if (mounted) context.pushReplacement('/receipt?id=$id');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _notSaved = true;
      });
    }
  }

  void _move(Alignment corner, Offset by) {
    const least = 0.1;
    final p = _part;
    final left = corner.x < 0, top = corner.y < 0;
    setState(
      () => _part = Rect.fromLTRB(
        left ? (p.left + by.dx).clamp(0, p.right - least) : p.left,
        top ? (p.top + by.dy).clamp(0, p.bottom - least) : p.top,
        left ? p.right : (p.right + by.dx).clamp(p.left + least, 1),
        top ? p.bottom : (p.bottom + by.dy).clamp(p.top + least, 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final photo = _photo;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(t.cropTitle, back: true),
              const SizedBox(height: 8),
              if (_failed || _notSaved)
                ProblemText(_failed ? t.photoUnreadable : t.saveProblem)
              else
                Text(t.cropHint),
              Expanded(
                child: Padding(
                  // Away from the edges, where Android takes a slide as "back".
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                  child: photo == null
                      ? null
                      : Center(
                          child: AspectRatio(
                            aspectRatio: photo.width / photo.height,
                            child: LayoutBuilder(
                              builder: (_, box) => _frame(photo, box.biggest),
                            ),
                          ),
                        ),
                ),
              ),
              FilledButton(
                onPressed: photo == null || _busy ? null : () => _done(photo),
                child: Text(t.cropDone, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _frame(ui.Image photo, Size size) {
    const reach = 48.0;
    final part = Rect.fromLTRB(
      _part.left * size.width,
      _part.top * size.height,
      _part.right * size.width,
      _part.bottom * size.height,
    );
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        RawImage(image: photo, fit: BoxFit.fill),
        CustomPaint(painter: _Outside(part)),
        for (final corner in const [
          Alignment.topLeft,
          Alignment.topRight,
          Alignment.bottomLeft,
          Alignment.bottomRight,
        ])
          Positioned.fromRect(
            key: ValueKey(corner),
            // Inside the photo: outside of it, a touch would not be felt.
            rect: Rect.fromLTWH(
              corner.x < 0 ? part.left : part.right - reach,
              corner.y < 0 ? part.top : part.bottom - reach,
              reach,
              reach,
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => _move(
                corner,
                Offset(d.delta.dx / size.width, d.delta.dy / size.height),
              ),
              child: Align(
                alignment: corner,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: AppColors.yellow,
                    border: Border.all(color: AppColors.ink, width: 2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Dims what will be cut off.
class _Outside extends CustomPainter {
  const _Outside(this.part);
  final Rect part;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(part),
      Paint()..color = const Color(0x99000000),
    )
    ..drawRect(
      part,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.yellow,
    );

  @override
  bool shouldRepaint(_Outside old) => old.part != part;
}
