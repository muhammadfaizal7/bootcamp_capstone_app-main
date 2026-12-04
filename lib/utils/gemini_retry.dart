import 'dart:async';

import 'package:google_generative_ai/google_generative_ai.dart';

bool isTemporaryGeminiServerError(GenerativeAIException error) {
  final statusText = RegExp(r'\[(\d{3})\]').firstMatch(error.message)?.group(1);
  final statusCode = int.tryParse(statusText ?? '');
  return statusCode == 429 ||
      statusCode == 500 ||
      statusCode == 502 ||
      statusCode == 503 ||
      statusCode == 504;
}

Future<T> retryGeminiRequest<T>(
  Future<T> Function() request, {
  Future<void> Function(Duration)? wait,
  Duration timeout = const Duration(seconds: 30),
  void Function()? onTimeout,
}) async {
  const maxAttempts = 3;

  for (var attempt = 1; attempt <= maxAttempts; attempt++) {
    try {
      return await request().timeout(timeout);
    } on TimeoutException {
      onTimeout?.call();
      rethrow;
    } on GenerativeAIException catch (error) {
      if (!isTemporaryGeminiServerError(error) || attempt == maxAttempts) {
        rethrow;
      }

      final delay = Duration(seconds: attempt);
      if (wait == null) {
        await Future<void>.delayed(delay);
      } else {
        await wait(delay);
      }
    }
  }

  throw StateError('Gemini retry loop ended unexpectedly.');
}
