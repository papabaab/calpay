import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/widgets.dart';
import '../../core/data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../backup/backup_section.dart' show lastBackupText;

/// Shown at the bottom of Settings, to know which build is on the phone. A test
/// compares it with pubspec.yaml, so that it always follows.
const appVersion = '0.1.0 (19)';

/// What the app asks of its releases on GitHub. Replaced in tests.
typedef Updates = ({
  /// The tag of the last one, as "v0.1.0-19".
  Future<String> Function() latest,

  /// Opens the browser on the file. False: the phone has none.
  Future<bool> Function() download,
});

/// None on iPhone, which installs nothing this way.
// ponytail: Google Play forbids an app to update itself. A build for the store
// needs this to be null, and the button goes away.
final updatesProvider = Provider<Updates?>(
  (_) => Platform.isAndroid ? (latest: _latest, download: _download) : null,
);

/// The newer version, as "0.1.0 (19)". Null when there is none, and also when
/// GitHub does not answer: nothing depends on it.
final newVersionProvider = FutureProvider.autoDispose<String?>((ref) async {
  final updates = ref.watch(updatesProvider);
  if (updates == null) return null;
  try {
    return newerThan(appVersion, await updates.latest());
  } catch (_) {
    return null;
  }
});

/// Compares the build numbers, which only ever go up.
String? newerThan(String version, String tag) {
  final found = RegExp(r'^v(\d+\.\d+\.\d+)-(\d{1,9})$').firstMatch(tag);
  final mine = RegExp(r'\((\d+)\)$').firstMatch(version);
  if (found == null || mine == null) return null;
  if (int.parse(found[2]!) <= int.parse(mine[1]!)) return null;
  return '${found[1]} (${found[2]})';
}

/// Sends nothing of the owner. GitHub sees the address of the connection.
Future<String> _latest() async {
  final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    return await () async {
      final request = await http.getUrl(
        Uri.https('api.github.com', '/repos/papabaab/calpay/releases/latest'),
      );
      final response = await request.close();
      if (response.statusCode != 200) throw const HttpException('no release');
      final answer = jsonDecode(await utf8.decodeStream(response)) as Map;
      return answer['tag_name'] as String;
    }().timeout(const Duration(seconds: 15));
  } finally {
    http.close(force: true);
  }
}

/// The browser downloads and Android installs: Calpay needs no permission to
/// install apps. Android refuses a file signed with another key.
Future<bool> _download() async {
  try {
    await const MethodChannel('calpay/browser').invokeMethod<void>(
      'open',
      'https://github.com/papabaab/calpay/releases/latest/download/calpay.apk',
    );
    return true;
  } on PlatformException {
    return false;
  }
}

/// Takes no room when there is nothing newer.
class UpdateLink extends ConsumerWidget {
  const UpdateLink({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(newVersionProvider).value;
    if (version == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: RowLink(
        AppLocalizations.of(context).updateAvailable(version),
        onTap: () => showSheet<void>(context, (_) => _UpdateSheet(version)),
      ),
    );
  }
}

class _UpdateSheet extends ConsumerStatefulWidget {
  const _UpdateSheet(this.version);
  final String version;

  @override
  ConsumerState<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends ConsumerState<_UpdateSheet> {
  bool _failed = false;

  Future<void> _download() async {
    final opened = await ref.read(updatesProvider)!.download();
    if (!mounted) return;
    opened ? Navigator.pop(context) : setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final dates = ref.watch(backupDatesProvider).value;
    return SheetBody(
      title: t.updateAvailable(widget.version),
      actions: [
        FilledButton(onPressed: _download, child: Text(t.updateDownload)),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.updateLater),
        ),
      ],
      children: [
        Text(t.updateBody),
        const SizedBox(height: 12),
        Text(
          '${lastBackupText(dates?.last, ref.watch(todayProvider), t)} '
          '${t.updateBackup}',
        ),
        if (_failed) ...[const SizedBox(height: 12), Text(t.updateNoBrowser)],
      ],
    );
  }
}
