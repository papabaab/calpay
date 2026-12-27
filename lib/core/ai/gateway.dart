/// The only code that talks to the AI (architecture 8.3). What leaves the phone
/// can be reviewed here.
library;

import 'dart:async';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase.dart';
import '../money/period.dart';
import '../data/entry_repository.dart' show NamedItem;
import '../data/chat_figures.dart';
import 'chat.dart';
import 'quick_list.dart';
import 'receipt.dart';

/// Always a stable version of the free tier. The only value to change when
/// Google retires it.
const aiModel = 'gemini-3.5-flash-lite';

enum AiProblem implements Exception {
  /// The owner has not agreed. Nothing was sent.
  off,
  offline,

  /// The free requests are used up for now.
  quota,

  /// An answer came, and it cannot be used.
  unusable,

  /// Google refused or failed.
  unavailable,
}

/// All that leaves the phone in one request. Only [content] and [photo] hold
/// something of the owner. [answer] is the format wanted: for a chat, it repeats
/// the names of the categories.
typedef AiRequest = ({
  String instruction,
  String content,
  Uint8List? photo,
  Schema answer,
});

/// Sends a request and returns the answer. Replaced in tests, which send
/// nothing. Throws an [AiProblem].
typedef AiSend = Future<String> Function(AiRequest request);

class AiGateway {
  AiGateway({required this._agreed, required this._send});
  final Future<bool> Function() _agreed;
  final AiSend _send;

  /// Turns a text such as "Lunch 2500, taxi 1500" into entries to review.
  Future<List<Proposal>> readList(
    String text,
    Choices choices,
    Day today,
  ) async {
    final answer = await _ask((
      instruction: quickListInstruction,
      content: quickListContent(text, choices, today),
      photo: null,
      answer: _entries,
    ));
    try {
      return readQuickList(answer, choices, today);
    } on FormatException {
      throw AiProblem.unusable;
    }
  }

  /// Reads the [photo] of a receipt, a JPEG without any hidden data. Returns the
  /// answer once [readReceipt] accepts it, to be read again when it is shown.
  Future<String> readReceiptPhoto(
    Uint8List photo,
    List<NamedItem> categories,
    Day today,
  ) async {
    final answer = await _ask((
      instruction: receiptInstruction,
      content: receiptContent(categories),
      photo: photo,
      answer: _receipt,
    ));
    try {
      readReceipt(answer, categories, today);
      return answer;
    } on FormatException {
      throw AiProblem.unusable;
    }
  }

  /// First request of a message: which figures it needs, or whether it holds
  /// entries, to be read with [readList]. No figure is sent. The
  /// answer comes in [language], named in English.
  Future<ChatPlan> planChat(
    String question,
    List<ChatTurn> before,
    Iterable<String> categories,
    Day today,
    String language,
  ) async {
    final answer = await _ask((
      instruction: chatInstruction,
      content: chatContent(question, before, categories, today, language),
      photo: null,
      answer: _chatPlan(categories),
    ));
    try {
      return readChatPlan(answer, question, categories, today);
    } on FormatException {
      throw AiProblem.unusable;
    }
  }

  /// Second request: words for the [results] of these [calls].
  Future<String> wordChat(
    String question,
    List<ChatCall> calls,
    List<ChatResult> results,
    Day today,
    String language,
  ) async {
    final answer = await _ask((
      instruction: chatAnswerInstruction,
      content: chatAnswerContent(question, calls, results, today, language),
      photo: null,
      answer: _chatText,
    ));
    try {
      return readChatText(answer);
    } on FormatException {
      throw AiProblem.unusable;
    }
  }

  /// Every request goes through here, and none leaves without the agreement.
  Future<String> _ask(AiRequest request) async {
    if (!await _agreed()) throw AiProblem.off;
    final answer = (await _send(request)).trim();
    if (answer.isEmpty) throw AiProblem.unusable;
    return answer;
  }
}

final _entries = Schema.array(
  items: Schema.object(
    properties: {
      'label': Schema.string(),
      'kind': Schema.enumString(enumValues: ['expense', 'income', 'other']),
      'amount': Schema.integer(nullable: true),
      'currency': Schema.string(),
      'date': Schema.string(nullable: true),
      'category': Schema.string(nullable: true),
      // Not a choice in a list, or the AI would have to pick a wrong one.
      'account': Schema.string(nullable: true),
    },
  ),
);

final _receipt = Schema.object(
  properties: {
    'isReceipt': Schema.boolean(),
    'merchant': Schema.string(nullable: true),
    'date': Schema.string(nullable: true),
    'currency': Schema.string(nullable: true),
    'total': Schema.string(nullable: true),
    'category': Schema.string(nullable: true),
    'items': Schema.array(
      items: Schema.object(
        properties: {
          'amount': Schema.string(nullable: true),
          'category': Schema.string(nullable: true),
        },
      ),
    ),
  },
);

Schema _chatPlan(Iterable<String> categories) => Schema.object(
  properties: {
    'calls': Schema.array(
      items: Schema.object(
        properties: {
          'function': Schema.enumString(
            enumValues: [for (final f in ChatFunction.values) f.name],
          ),
          'period': Schema.string(nullable: true),
          'date': Schema.string(nullable: true),
          // A choice in a list: written freely, "Santé" once became "Sant©".
          'category': categories.isEmpty
              ? Schema.string(nullable: true)
              : Schema.enumString(
                  enumValues: [...categories.toSet()],
                  nullable: true,
                ),
        },
      ),
    ),
    'entries': Schema.boolean(),
    'refusal': Schema.enumString(
      enumValues: [for (final r in ChatRefusal.values) r.name],
      nullable: true,
    ),
    'text': Schema.string(nullable: true),
  },
);

final _chatText = Schema.object(properties: {'text': Schema.string()});

/// The kind of the last failure, shown under the message. Never its text, which
/// could repeat what was sent.
String? lastAiError;

String aiErrorKind(Object e) {
  final code = RegExp(r'code: (\d+)|\((-\d+)\)').firstMatch('$e');
  return [
    e is FirebaseException ? '${e.plugin}/${e.code}' : '${e.runtimeType}',
    ?code?[1] ?? code?[2],
  ].join(' ');
}

Future<FirebaseAI>? _ai;

/// Started by the first request and never at launch.
///
/// A Firebase app of its own, because the AI package adds the identity of the
/// person signed in to the default app. Google has no need of it here.
Future<FirebaseAI> _start() async {
  final app = await Firebase.initializeApp(
    name: 'ai',
    options: firebaseOptions,
  );
  final check = FirebaseAppCheck.instanceFor(app: app);
  await check.activate(
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
  );
  // Only a request may use the network.
  await check.setTokenAutoRefreshEnabled(false);
  return FirebaseAI.googleAI(app: app);
}

Future<String> sendToGoogle(AiRequest request) async {
  final GenerateContentResponse answer;
  try {
    final ai = await (_ai ??= _start().onError<Object>((e, s) {
      _ai = null; // the next request tries again
      Error.throwWithStackTrace(e, s);
    }));
    answer = await ai
        .generativeModel(
          model: aiModel,
          systemInstruction: Content.system(request.instruction),
          generationConfig: GenerationConfig(
            temperature: 0,
            responseMimeType: 'application/json',
            responseSchema: request.answer,
          ),
        )
        .generateContent([
          Content.multi([
            if (request.photo case final photo?)
              InlineDataPart('image/jpeg', photo),
            TextPart(request.content),
          ]),
        ])
        .timeout(Duration(seconds: request.photo == null ? 30 : 60));
  } on QuotaExceeded {
    throw AiProblem.quota;
  } on TimeoutException {
    throw AiProblem.offline;
  } catch (e) {
    lastAiError = aiErrorKind(e);
    throw await _online() ? AiProblem.unavailable : AiProblem.offline;
  }
  try {
    return answer.text ?? '';
  } catch (_) {
    throw AiProblem.unusable; // stopped by Google's filters
  }
}

Future<bool> _online() async {
  try {
    await InternetAddress.lookup(
      'firebasevertexai.googleapis.com',
    ).timeout(const Duration(seconds: 8));
    return true;
  } catch (_) {
    return false;
  }
}
