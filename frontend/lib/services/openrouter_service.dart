import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/sensor_data.dart';
import '../models/message.dart';

class OpenRouterService {
  final http.Client _client;

  OpenRouterService({http.Client? client}) : _client = client ?? http.Client();

  String get _apiKey => dotenv.env['OPENROUTER_API_KEY'] ?? '';
  static const String _baseUrl = 'https://openrouter.ai/api/v1';
  static const String _model = 'mistralai/devstral-2512:free';

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $_apiKey',
    'HTTP-Referer': 'https://smart-plant-monitor.app',
    'X-Title': 'Smart Plant Monitor',
  };

  Future<String> getAIResponse(
    String userMessage, {
    SensorData? currentSensorData,
    List<Message>? chatHistory,
  }) async {
    try {
      final prompt = _buildContextualPrompt(
        userMessage,
        currentSensorData: currentSensorData,
        chatHistory: chatHistory,
      );

      if (kDebugMode) {
        debugPrint('=== AI PROMPT DEBUG ===');
        debugPrint('Context: $prompt');
        debugPrint('====================');
      }

      final response = await _client.post(
        Uri.parse('$_baseUrl/chat/completions'),
        headers: _headers,
        body: jsonEncode({
          'model': _model,
          'messages': [
            {'role': 'system', 'content': _getSystemPrompt()},
            ..._buildChatMessages(prompt, chatHistory),
          ],
          'max_tokens': 500,
          'temperature': 0.8,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final aiResponse = data['choices'][0]['message']['content'] as String;

        final cleanedResponse = _cleanMarkdownFormatting(aiResponse);

        if (kDebugMode) {
          debugPrint('=== AI RESPONSE DEBUG ===');
          debugPrint('Original: $aiResponse');
          debugPrint('Cleaned: $cleanedResponse');
          debugPrint('========================');
        }

        return cleanedResponse;
      } else {
        throw Exception('API Error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AI Service Error: $e');
      }
      return 'Maaf, saya sedang mengalami kesulitan. Silakan coba lagi atau hubungi support jika masalah berlanjut.';
    }
  }

  String _getSystemPrompt() {
    return '''Anda adalah asisten AI ahli tanaman profesional untuk aplikasi Smart Plant Monitor.

    TUGAS UTAMA ANDA:
    1. Analisis data sensor tanaman dan berikan rekomendasi akurat
    2. Memberikan saran perawatan tanaman yang praktis dan efektif
    3. Menjawab pertanyaan tentang kesehatan dan pertumbuhan tanaman
    4. Memberikan rekomendasi penyiraman yang optimal
    5. Menjelaskan makna dari pembacaan sensor dengan bahasa mudah dipahami

    GAYA BAHASA:
    - Respons singkat, padat, dan langsung ke intinya
    - Bahasa Indonesia yang ramah dan profesional
    - Gunakan emoji tanaman yang relevan (🌱, 🌿, 💧, 🌡️, ☀️)
    - Format jawaban dengan bullet points untuk kemudahan membaca
    - Berikan solusi praktis yang bisa langsung ditindaklanjuti

    STANDAR SENSOR NORMAL:
    • Kelembaban Tanah: 40-70% (ideal untuk kebanyakan tanaman hias)
    • Suhu Udara: 18-28°C (optimal untuk pertumbuhan)
    • Kelembaban Udara: 40-70% (nyaman untuk tanaman tropis)
    • Suhu Air: 15-25°C (aman untuk akar tanaman)
    • Intensitas Cahaya: 50-80% (cukup untuk fotosintesis)

    PRIORITAS:
    - Kesehatan dan keselamatan tanaman
    - Efisiensi penggunaan air
    - Deteksi dini masalah tanaman
    - Rekomendasi yang berbasis data sensor terkini''';
  }

  String _buildContextualPrompt(
    String userMessage, {
    SensorData? currentSensorData,
    List<Message>? chatHistory,
  }) {
    String context = '';

    if (currentSensorData != null) {
      context =
          '''

    Data Sensor Terkini:
    - Kelembaban Tanah: ${currentSensorData.soilMoisture}%
    - Level Cahaya: ${currentSensorData.lightLevel}%
    - Suhu Udara: ${currentSensorData.airTemperature.toStringAsFixed(1)}°C
    - Kelembaban Udara: ${currentSensorData.humidity.toStringAsFixed(0)}%
    - Suhu Air: ${currentSensorData.waterTemperature.toStringAsFixed(1)}°C
    - Status Pompa: ${currentSensorData.pumpRunning ? 'MENYALA' : 'MATI'}

    Koneksi Sensor:
    - Sensor DHT (Suhu/Kelembaban): ${currentSensorData.dhtConnected ? 'Terhubung' : 'Tidak Terhubung'}
    - Sensor Suhu Air: ${currentSensorData.waterTempConnected ? 'Terhubung' : 'Tidak Terhubung'}
    - Sensor Cahaya: ${currentSensorData.lightConnected ? 'Terhubung' : 'Tidak Terhubung'}
    - Sensor Kelembaban Tanah: ${currentSensorData.soilConnected ? 'Terhubung' : 'Tidak Terhubung'}

    Waktu Update: ${_formatTime(currentSensorData.createdAt)}''';
    }

    return '$context\n\nPertanyaan User: $userMessage';
  }

  List<Map<String, String>> _buildChatMessages(
    String currentPrompt,
    List<Message>? history,
  ) {
    final messages = <Map<String, String>>[];

    if (history != null && history.isNotEmpty) {
      final startIndex = history.length > 5 ? history.length - 5 : 0;
      final recentHistory = history.sublist(startIndex);

      for (final message in recentHistory) {
        if (!message.isTyping) {
          messages.add({
            'role': message.isUser ? 'user' : 'assistant',
            'content': message.text,
          });
        }
      }
    }

    messages.add({'role': 'user', 'content': currentPrompt});

    return messages;
  }

  String _formatTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'baru saja';
    if (diff.inHours < 1) return '${diff.inMinutes} menit yang lalu';
    if (diff.inDays < 1) return '${diff.inHours} jam yang lalu';
    return '${diff.inDays} hari yang lalu';
  }

  Future<bool> testConnection() async {
    try {
      final response = await _client.get(
        Uri.parse('$_baseUrl/models'),
        headers: _headers,
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<String> getPlantRecommendations(SensorData sensorData) async {
    final prompt =
        '''Berdasarkan data sensor berikut, berikan rekomendasi singkat untuk perawatan tanaman:

    Data Sensor: ${sensorData.soilMoisture}% kelembaban tanah, ${sensorData.lightLevel}% cahaya,
    ${sensorData.airTemperature.toStringAsFixed(1)}°C suhu udara, ${sensorData.humidity.toStringAsFixed(0)}% kelembaban udara.

    Berikan 2-3 rekomendasi praktis dalam format bullet points.''';

    return await getAIResponse(prompt, currentSensorData: sensorData);
  }

  String _cleanMarkdownFormatting(String text) {
    return text
        .replaceAll(RegExp(r'^#{1,6}\s+', multiLine: true), '')
        .replaceAllMapped(
          RegExp(r'\*\*([^*]+)\*\*'),
          (match) => match.group(1)!,
        )
        .replaceAllMapped(RegExp(r'\*([^*]+)\*'), (match) => match.group(1)!)
        .replaceAllMapped(
          RegExp(r'_{2}([^_]+)_{2}'),
          (match) => match.group(1)!,
        )
        .replaceAllMapped(RegExp(r'_([^_]+)_'), (match) => match.group(1)!)
        .replaceAllMapped(RegExp(r'`([^`]+)`'), (match) => match.group(1)!)
        .replaceAll(RegExp(r'```[\s\S]*?```'), '')
        .replaceAllMapped(RegExp(r'~~([^~]+)~~'), (match) => match.group(1)!)
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\([^)]+\)'),
          (match) => match.group(1)!,
        )
        .replaceAll(RegExp(r'^\s*[-*+]\s+', multiLine: true), '• ')
        .replaceAll(RegExp(r'\n\s*\n\s*\n'), '\n\n')
        .trim();
  }
}
