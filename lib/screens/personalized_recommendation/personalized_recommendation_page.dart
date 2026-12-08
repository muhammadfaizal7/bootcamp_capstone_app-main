import 'package:capstone_app/models/analysis_history.dart';
import 'package:capstone_app/utils/gen_ai_prompt.dart';
import 'package:capstone_app/utils/gemini_retry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart' show Html;
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:http/http.dart' as http;

import '../../env/env.dart';

class PersonalizedRecommendationPage extends StatefulWidget {
  final String recommendationContent;
  final AnalysisHistory analysisHistory;

  const PersonalizedRecommendationPage({
    super.key,
    required this.recommendationContent,
    required this.analysisHistory,
  });

  @override
  State<PersonalizedRecommendationPage> createState() =>
      _PersonalizedRecommendationPageState();
}

class _PersonalizedRecommendationPageState
    extends State<PersonalizedRecommendationPage> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];

  final List<Content> _conversationHistory = [];
  bool _isSending = false;
  bool _isCancelling = false;
  bool _requestWasCancelled = false;
  String? _errorMessage;
  http.Client? _activeHttpClient;

  @override
  void dispose() {
    _activeHttpClient?.close();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rekomendasi & Tanya AI')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                children: [
                  Html(data: widget.recommendationContent),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),
                  Text(
                    'Tanya lanjutan',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tanyakan cara memahami atau menerapkan rekomendasi di atas. '
                    'Percakapan ini membutuhkan internet dan tidak disimpan.',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Jangan kirim nama lengkap, alamat, atau identitas anak. '
                    'AI bukan pengganti tenaga kesehatan.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  for (final message in _messages) _buildMessage(message),
                  if (_isSending) _buildTypingIndicator(),
                  if (_errorMessage != null) _buildErrorMessage(),
                ],
              ),
            ),
            _buildComposer(context),
          ],
        ),
      ),
    );
  }

  Widget _buildMessage(_ChatMessage message) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: message.isUser
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(message.text),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_isCancelling)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const SizedBox(
                width: 16,
                height: 16,
                child: Icon(Icons.hourglass_top, size: 16),
              ),
            const SizedBox(width: 8),
            Text(
              _isCancelling
                  ? 'Membatalkan permintaan...'
                  : 'AI sedang menyiapkan jawaban...',
            ),
            if (!_isCancelling) ...[
              const SizedBox(width: 4),
              TextButton(
                onPressed: _cancelRequest,
                child: const Text('Batalkan'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorMessage() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer(BuildContext context) {
    final canSend = !_isSending && _messageController.text.trim().isNotEmpty;
    return Material(
      elevation: 4,
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _messageController,
                minLines: 1,
                maxLines: 4,
                enabled: !_isSending,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Tulis pertanyaan...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Kirim pertanyaan',
              onPressed: canSend ? _sendMessage : null,
              icon: const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _isSending) return;

    setState(() {
      _messages.add(_ChatMessage(text: message, isUser: true));
      _messageController.clear();
      _isSending = true;
      _isCancelling = false;
      _requestWasCancelled = false;
      _errorMessage = null;
    });
    _scrollToBottom();

    final httpClient = http.Client();
    _activeHttpClient = httpClient;
    try {
      final apiKey = Env.geminiApiKey.trim();
      if (apiKey.isEmpty || apiKey == 'your_gemini_api_key') {
        throw StateError(
          'API key Gemini belum diatur. Isi GEMINI_API_KEY di file .env '
          'dan jalankan ulang build_runner.',
        );
      }

      final response = await generateWithGeminiFallback((modelName) {
        if (_requestWasCancelled) {
          throw StateError('Permintaan chat dibatalkan.');
        }
        final model = GenerativeModel(
          model: modelName,
          apiKey: apiKey,
          httpClient: httpClient,
          systemInstruction: Content.system(
            GenAiPrompt.getChatSystemInstruction(
              widget.analysisHistory,
              widget.recommendationContent,
            ),
          ),
        );
        return model.generateContent([
          ..._conversationHistory,
          Content.text(message),
        ]);
      });
      final answer = response.text?.trim();
      if (answer == null || answer.isEmpty) {
        throw StateError('Gemini tidak mengembalikan jawaban teks.');
      }
      if (_requestWasCancelled) {
        _setError('Permintaan dibatalkan. Pesan dikembalikan ke kolom chat.');
        return;
      }

      if (!mounted) return;
      _conversationHistory
        ..add(Content.text(message))
        ..add(Content.model([TextPart(answer)]));
      setState(() => _messages.add(_ChatMessage(text: answer, isUser: false)));
    } on InvalidApiKey {
      _handleRequestError(
        'API key Gemini ditolak. Pastikan key masih aktif dan memiliki akses '
        'ke Gemini API.',
      );
    } on UnsupportedUserLocation {
      _handleRequestError('Layanan Gemini tidak tersedia di lokasi jaringan ini.');
    } on ServerException catch (error) {
      _handleRequestError(
        isTemporaryGeminiServerError(error)
            ? 'Layanan Gemini sedang sibuk atau tidak tersedia sementara. '
                  'Coba kirim kembali beberapa saat lagi.'
            : 'Layanan Gemini gagal memproses pesan: ${error.message}',
      );
    } on GenerativeAIException catch (error) {
      _handleRequestError(
        isTemporaryGeminiServerError(error)
            ? 'Layanan Gemini sedang sibuk atau tidak tersedia sementara. '
                  'Coba kirim kembali beberapa saat lagi.'
            : 'Layanan Gemini gagal memproses pesan: ${error.message}',
      );
    } catch (error) {
      _handleRequestError(
        'Pesan tidak terkirim. Periksa koneksi internet. Detail: $error',
      );
    } finally {
      httpClient.close();
      if (identical(_activeHttpClient, httpClient)) {
        _activeHttpClient = null;
      }
      if (mounted) {
        setState(() {
          _isSending = false;
          _isCancelling = false;
        });
        _scrollToBottom();
      }
    }
  }

  void _cancelRequest() {
    if (!_isSending || _isCancelling) return;
    setState(() => _isCancelling = true);
    _requestWasCancelled = true;
    _activeHttpClient?.close();
  }

  void _handleRequestError(String message) {
    _setError(
      _requestWasCancelled
          ? 'Permintaan dibatalkan. Pesan dikembalikan ke kolom chat.'
          : message,
    );
  }

  void _setError(String message) {
    if (!mounted) return;
    var failedText = _messageController.text;
    setState(() {
      if (_messages.isNotEmpty && _messages.last.isUser) {
        failedText = _messages.removeLast().text;
      }
      _errorMessage = message;
      _messageController.text = failedText;
      _messageController.selection = TextSelection.collapsed(
        offset: _messageController.text.length,
      );
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }
}

class _ChatMessage {
  final String text;
  final bool isUser;

  const _ChatMessage({required this.text, required this.isUser});
}
