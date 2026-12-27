import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/providers.dart';

/// Read with the database, so that the first screen is already right.
final languageAtStartProvider = Provider<String?>((_) => null);

/// The language chosen in Settings. Null: the phone's.
final languageProvider = NotifierProvider<Language, String?>(Language.new);

class Language extends Notifier<String?> {
  @override
  String? build() => ref.watch(languageAtStartProvider);

  Future<void> pick(String code) async {
    await ref.read(ownerRepositoryProvider).setLanguage(code);
    state = code;
  }
}
