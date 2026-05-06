import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/message.dart';
import '../models/sensor_data.dart';
import '../services/openrouter_service.dart';
import '../utils/constants.dart';
import 'dart:async';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final OpenRouterService _openRouterService = OpenRouterService();

  final supabase = Supabase.instance.client;
  final List<Message> _messages = [];
  bool _isLoading = false;
  SensorData? _currentSensorData;
  String? _connectionError;
  StreamSubscription<List<Map<String, dynamic>>>? _sensorStream;

  final List<String> _quickActions = [
    'Bagaimana kondisi tanaman saya?',
    'Kapan waktu yang tepat menyiram?',
    'Apa yang perlu saya perhatikan?',
    'Analisis data sensor',
  ];

  @override
  void initState() {
    super.initState();
    _initializeChat();
    _setupSensorStream();
  }

  Future<void> _initializeChat() async {
    final welcomeMessage = Message.ai(
      id: 'welcome',
      text: '🌱 Halo! Saya asisten AI untuk Smart Plant Monitor Anda. '
          'Saya bisa membantu menganalisis data sensor dan memberikan saran perawatan tanaman. '
          'Ada yang bisa saya bantu hari ini?',
    );

    setState(() {
      _messages.add(welcomeMessage);
    });

    final isConnected = await _openRouterService.testConnection();
    if (!isConnected) {
      setState(() {
        _connectionError = 'Tidak dapat terhubung ke layanan AI. Periksa koneksi internet Anda.';
      });
    }
  }

  void _setupSensorStream() {
    _sensorStream = supabase
        .from('sensor_data')
        .stream(primaryKey: ['id'])
        .eq('device_id', Constants.deviceId)
        .order('created_at')
        .limit(1)
        .listen((data) {
      if (data.isNotEmpty && mounted) {
        setState(() {
          _currentSensorData = SensorData.fromJson(data.last);
        });
      }
    }, onError: (e) {
      if (kDebugMode) {
        debugPrint('Error loading sensor data for chat: $e');
      }
    });
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty || _isLoading) return;

    final userMessage = _messageController.text.trim();
    _messageController.clear();

    final userMsg = Message.user(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      text: userMessage,
    );

    setState(() {
      _messages.add(userMsg);
      _isLoading = true;
    });

    final typingId = (DateTime.now().millisecondsSinceEpoch + 1).toString();
    final typingMsg = Message.typing(id: typingId);

    setState(() {
      _messages.add(typingMsg);
    });

    _scrollToBottom();

    try {
      final aiResponse = await _openRouterService.getAIResponse(
        userMessage,
        currentSensorData: _currentSensorData,
        chatHistory: _messages.where((m) => !m.isTyping).toList(),
      );

      setState(() {
        _messages.removeWhere((m) => m.id == typingId);
        _messages.add(Message.ai(
          id: typingId,
          text: aiResponse,
        ));
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _messages.removeWhere((m) => m.id == typingId);
        _messages.add(Message.ai(
          id: typingId,
          text: 'Maaf, terjadi kesalahan saat memproses permintaan Anda. Silakan coba lagi.',
        ));
        _isLoading = false;
      });
    }

    _scrollToBottom();
  }

  Future<void> _sendQuickAction(String action) async {
    _messageController.text = action;
    await _sendMessage();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget _buildMessageBubble(Message message) {
    final isUser = message.isUser;

    if (message.isTyping) {
      return _buildTypingIndicator();
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.smart_toy,
                color: Colors.green.shade700,
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isUser ? Colors.green.shade500 : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(20),
                border: isUser ? null : Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text,
                    style: TextStyle(
                      color: isUser ? Colors.white : Colors.black87,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatMessageTime(message.timestamp),
                    style: TextStyle(
                      color: isUser ? Colors.white70 : Colors.grey.shade500,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blue.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.person,
                color: Colors.blue.shade700,
                size: 20,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.green.shade100,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.smart_toy,
              color: Colors.green.shade700,
              size: 20,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDot(0),
                const SizedBox(width: 4),
                _buildDot(1),
                const SizedBox(width: 4),
                _buildDot(2),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 600),
      builder: (context, value, child) {
        return Transform.scale(
          scale: value,
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: Colors.grey.shade600,
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickActions() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      height: 60,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _quickActions.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          return ActionChip(
            label: Text(_quickActions[index]),
            onPressed: _isLoading ? null : () => _sendQuickAction(_quickActions[index]),
            backgroundColor: Colors.green.shade50,
            side: BorderSide(color: Colors.green.shade200),
            labelStyle: TextStyle(
              color: Colors.green.shade700,
              fontSize: 12,
            ),
          );
        },
      ),
    );
  }

  Widget _buildSensorContext() {
    if (_currentSensorData == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.sensors, color: Colors.blue.shade700, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Data tersedia: Kelembaban ${_currentSensorData!.soilMoisture}%, '
              'Cahaya ${_currentSensorData!.lightLevel}%',
              style: TextStyle(
                color: Colors.blue.shade700,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Data diperbarui secara real-time'), duration: Duration(seconds: 1)),
              );
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Refresh',
              style: TextStyle(
                color: Colors.blue.shade700,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatMessageTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inHours < 1) return '${diff.inMinutes}m lalu';
    if (diff.inDays < 1) return '${diff.inHours}j lalu';

    return '${time.hour}:${time.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Plant Assistant'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        elevation: 2,
        actions: [
          if (_connectionError != null)
            IconButton(
              icon: const Icon(Icons.warning_amber_rounded),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(_connectionError!),
                    backgroundColor: Colors.orange,
                  ),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          _buildSensorContext(),
          _buildQuickActions(),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                return _buildMessageBubble(_messages[index]);
              },
            ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              decoration: InputDecoration(
                hintText: 'Tanya tentang tanaman Anda...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide(color: Colors.green.shade500),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              maxLines: null,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: _isLoading ? Colors.grey.shade400 : Colors.green.shade500,
            child: IconButton(
              icon: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.send, color: Colors.white),
              onPressed: _isLoading ? null : _sendMessage,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _sensorStream?.cancel();
    super.dispose();
  }
}