import 'package:capstone_app/models/analysis_history.dart';
import 'package:capstone_app/services/auth_service.dart';
import 'package:capstone_app/services/firestore_service.dart';
import 'package:capstone_app/utils/gen_ai_prompt.dart';
import 'package:capstone_app/utils/gemini_retry.dart';
import 'package:capstone_app/utils/ui_state.dart';
import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:http/http.dart' as http;

import '../env/env.dart';

class AnalysisResultProvider extends ChangeNotifier {
  final FirestoreService _firestoreService;
  final AuthService _authService;

  final AnalysisHistory _analysisHistory;

  AnalysisHistory get analysisHistory => _analysisHistory;

  String? _recommendation;

  String? get recommendation => _recommendation;

  String? _recommendationErrorMessage;

  String? get recommendationErrorMessage => _recommendationErrorMessage;

  AnalysisResultProvider(
    this._analysisHistory,
    this._firestoreService,
    this._authService,
  ) {
    _recommendation = _analysisHistory.recommendation;
  }

  UiState<bool> _uiState = UiNoneState();

  UiState<bool> get uiState => _uiState;

  bool _isDataUpdated = false;

  bool get isDataUpdated => _isDataUpdated;

  bool? _lastSaveWasSynced;

  bool? get lastSaveWasSynced => _lastSaveWasSynced;

  http.Client? _recommendationHttpClient;
  bool _recommendationCancelled = false;

  bool get recommendationCancelled => _recommendationCancelled;

  void cancelRecommendation() {
    _recommendationCancelled = true;
    _recommendationHttpClient?.close();
  }

  Future<bool> getRecommendation() async {
    _recommendationErrorMessage = null;
    _recommendationCancelled = false;
    notifyListeners();
    final httpClient = http.Client();
    _recommendationHttpClient = httpClient;

    try {
      final apiKey = Env.geminiApiKey.trim();
      if (apiKey.isEmpty || apiKey == 'your_gemini_api_key') {
        throw StateError(
          'API key Gemini belum diatur. Isi GEMINI_API_KEY di file .env '
          'dan jalankan ulang build_runner.',
        );
      }

      final prompt = _analysisHistory.is3t
          ? GenAiPrompt.get3TRecommendationPrompt(_analysisHistory)
          : GenAiPrompt.getRecommendationPrompt(_analysisHistory);
      final content = [Content.text(prompt)];
      final response = await generateWithGeminiFallback((modelName) {
        if (_recommendationCancelled) {
          throw StateError('Permintaan rekomendasi dibatalkan.');
        }
        final model = GenerativeModel(
          model: modelName,
          apiKey: apiKey,
          httpClient: httpClient,
          systemInstruction: Content.system(GenAiPrompt.getSystemInstruction()),
        );
        return model.generateContent(content);
      });
      final recommendation = response.text?.trim();

      if (recommendation == null || recommendation.isEmpty) {
        throw StateError('Gemini tidak mengembalikan teks rekomendasi.');
      }
      if (_recommendationCancelled) return false;

      _recommendation = recommendation;
      _isDataUpdated = true;
      return true;
    } on InvalidApiKey catch (error) {
      if (!_recommendationCancelled) {
        _recommendationErrorMessage =
            'API key Gemini ditolak. Pastikan key masih aktif dan memiliki '
            'akses ke Gemini API.';
      }
      debugPrint('Gemini recommendation failed: ${error.message}');
    } on UnsupportedUserLocation catch (error) {
      if (!_recommendationCancelled) {
        _recommendationErrorMessage =
            'Layanan Gemini tidak tersedia di lokasi jaringan ini.';
      }
      debugPrint('Gemini recommendation failed: ${error.message}');
    } on ServerException catch (error) {
      if (!_recommendationCancelled) {
        _recommendationErrorMessage = isTemporaryGeminiServerError(error)
            ? 'Layanan Gemini sedang sibuk atau tidak tersedia sementara. '
                  'Coba kembali beberapa saat lagi.'
            : 'Layanan Gemini gagal memproses permintaan: ${error.message}';
      }
      debugPrint('Gemini recommendation failed: ${error.message}');
    } on GenerativeAIException catch (error) {
      if (!_recommendationCancelled) {
        _recommendationErrorMessage = isTemporaryGeminiServerError(error)
            ? 'Layanan Gemini sedang sibuk atau tidak tersedia sementara. '
                  'Coba kembali beberapa saat lagi.'
            : 'Layanan Gemini gagal memproses permintaan: ${error.message}';
      }
      debugPrint('Gemini recommendation failed: ${error.message}');
    } catch (e) {
      if (!_recommendationCancelled) {
        _recommendationErrorMessage =
            'Tidak dapat menghubungi Gemini. Periksa koneksi internet dan '
            'konfigurasi API key. Detail: $e';
      }
      debugPrint('Gemini recommendation failed: $e');
    } finally {
      httpClient.close();
      if (identical(_recommendationHttpClient, httpClient)) {
        _recommendationHttpClient = null;
      }
      notifyListeners();
    }

    return false;
  }

  Future<void> saveAnalysis() async {
    _uiState = UiLoadingState();
    notifyListeners();

    try {
      final userId = _authService.currentUser?.uid;
      if (userId == null) {
        throw StateError(
          'Sesi pengguna tidak tersedia. Silakan masuk kembali.',
        );
      }

      analysisHistory.recommendation = _recommendation;
      final result = isDataUpdated && !analysisHistory.isNewData
          ? await _firestoreService.updateAnalysisHistory(
              userId,
              analysisHistory,
            )
          : await _firestoreService.saveAnalysisHistory(
              userId,
              analysisHistory,
            );
      _lastSaveWasSynced = result.isSynced;
      _uiState = UiSuccessState(true);
    } catch (e) {
      _uiState = UiErrorState('Terjadi Kesalahan', e.toString());
    } finally {
      notifyListeners();
    }
  }

  void resetState() {
    _uiState = UiNoneState();
    _lastSaveWasSynced = null;
    notifyListeners();
  }
}
