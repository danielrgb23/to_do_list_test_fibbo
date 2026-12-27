import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

import '../../domain/ai_assistant.dart';
import 'capture_schema.dart';
import 'gemini_ai_assistant.dart';

/// Liga o [GeminiAiAssistant] ao Firebase AI Logic.
///
/// A chave da API fica no Firebase, não no app. O App Check é o que impede que
/// outro programa use a cota do projeto.
Future<JsonGenerator> createFirebaseJsonGenerator({
  required String model,
}) async {
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
    providerApple: kDebugMode
        ? const AppleDebugProvider()
        : const AppleDeviceCheckProvider(),
  );

  final generativeModel = FirebaseAI.googleAI().generativeModel(
    model: model,
    systemInstruction: Content.system(GeminiAiAssistant.systemInstruction),
    generationConfig: GenerationConfig(
      responseMimeType: 'application/json',
      responseJsonSchema: CaptureSchema.json,
    ),
  );

  return (String prompt) async {
    try {
      final response = await generativeModel.generateContent([
        Content.text(prompt),
      ]);
      return response.text;
    } on Exception catch (error) {
      throw AiException(_failureFor(error), error);
    }
  };
}

AiFailure _failureFor(Exception error) {
  return switch (error) {
    QuotaExceeded() => AiFailure.quotaExceeded,
    InvalidApiKey() ||
    ServiceApiNotEnabled() ||
    UnsupportedUserLocation() => AiFailure.notConfigured,
    FirebaseAISdkException() => AiFailure.invalidResponse,
    // Erro do servidor, resposta bloqueada ou App Check recusado.
    FirebaseAIException() || FirebaseException() => AiFailure.unavailable,
    _ => AiFailure.network,
  };
}
