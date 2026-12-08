import 'dart:async';

import 'package:capstone_app/utils/gemini_retry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

void main() {
  group('retryGeminiRequest', () {
    test(
      'retries temporary 503 errors and returns the successful response',
      () async {
        var attempts = 0;
        final delays = <Duration>[];

        final result = await retryGeminiRequest(() async {
          attempts++;
          if (attempts < 3) {
            throw GenerativeAIException('Server Error [503]: UNAVAILABLE');
          }
          return 'recommendation';
        }, wait: (duration) async => delays.add(duration));

        expect(result, 'recommendation');
        expect(attempts, 3);
        expect(delays, [
          const Duration(seconds: 1),
          const Duration(seconds: 2),
        ]);
      },
    );

    test('does not retry non-temporary server errors', () async {
      var attempts = 0;

      await expectLater(
        retryGeminiRequest(() async {
          attempts++;
          throw ServerException('Server Error [400]: INVALID_ARGUMENT');
        }),
        throwsA(isA<GenerativeAIException>()),
      );

      expect(attempts, 1);
    });

    test('does not retry rate-limit errors', () async {
      var attempts = 0;

      await expectLater(
        retryGeminiRequest(() async {
          attempts++;
          throw ServerException('Server Error [429]: RESOURCE_EXHAUSTED');
        }),
        throwsA(isA<GenerativeAIException>()),
      );

      expect(attempts, 1);
    });

    test('stops after three temporary failures', () async {
      var attempts = 0;

      await expectLater(
        retryGeminiRequest(() async {
          attempts++;
          throw GenerativeAIException('Server Error [503]: UNAVAILABLE');
        }, wait: (_) async {}),
        throwsA(isA<GenerativeAIException>()),
      );

      expect(attempts, 3);
    });

    test('does not impose a fixed deadline on an in-flight request', () async {
      final response = Completer<String>();
      var completed = false;
      final request = retryGeminiRequest(() => response.future).then((value) {
        completed = true;
        return value;
      });

      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(completed, isFalse);

      response.complete('recommendation');
      expect(await request, 'recommendation');
    });
  });

  group('generateWithGeminiFallback', () {
    test('uses the fallback model after a rate-limit error', () async {
      final attemptedModels = <String>[];

      final result = await generateWithGeminiFallback((modelName) async {
        attemptedModels.add(modelName);
        if (modelName == 'primary') {
          throw ServerException('Server Error [429]: RESOURCE_EXHAUSTED');
        }
        return 'recommendation';
      }, models: ['primary', 'fallback']);

      expect(result, 'recommendation');
      expect(attemptedModels, ['primary', 'fallback']);
    });

    test('does not switch models for a non-retryable request error', () async {
      final attemptedModels = <String>[];

      await expectLater(
        generateWithGeminiFallback((modelName) async {
          attemptedModels.add(modelName);
          throw ServerException('Server Error [400]: INVALID_ARGUMENT');
        }, models: ['primary', 'fallback']),
        throwsA(isA<GenerativeAIException>()),
      );

      expect(attemptedModels, ['primary']);
    });
  });
}
