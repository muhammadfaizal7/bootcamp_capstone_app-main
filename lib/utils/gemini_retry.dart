import 'package:google_generative_ai/google_generative_ai.dart';

const geminiModelFallbacks = ['gemini-3.8-flash', 'gemini-3.5-flash-lite'];

int? _geminiStatusCode(GenerativeAIException error) {
  final statusText = RegExp(r'\[(\d{3})\]').firstMatch(error.message)?.group(1);
  return int.tryParse(statusText ?? '');
}

bool isTemporaryGeminiServerError(GenerativeAIException error) {
  final statusCode = _geminiStatusCode(error);
  return statusCode == 429 ||
      statusCode == 500 ||
      statusCode == 502 ||
      statusCode == 503 ||
      statusCode == 504;
}

bool _shouldTryFallbackModel(GenerativeAIException error) {
  final statusCode = _geminiStatusCode(error);
  return statusCode == 404 || isTemporaryGeminiServerError(error);
}

Future<T> generateWithGeminiFallback<T>(
  Future<T> Function(String modelName) generate, {
  List<String> models = geminiModelFallbacks,
}) async {
  if (models.isEmpty) {
    throw ArgumentError.value(models, 'models', 'Must not be empty.');
  }

  for (var index = 0; index < models.length; index++) {
    try {
      return await retryGeminiRequest(() => generate(models[index]));
    } on GenerativeAIException catch (error) {
      if (index == models.length - 1 || !_shouldTryFallbackModel(error)) {
        rethrow;
      }
    }
  }

  throw StateError('Gemini fallback loop ended unexpectedly.');
}

Future<T> retryGeminiRequest<T>(
  Future<T> Function() request, {
  Future<void> Function(Duration)? wait,
}) async {
  const maxAttempts = 3;

  for (var attempt = 1; attempt <= maxAttempts; attempt++) {
    try {
      return await request();
    } on GenerativeAIException catch (error) {
      if (!isTemporaryGeminiServerError(error) ||
          _geminiStatusCode(error) == 429 ||
          attempt == maxAttempts) {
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
