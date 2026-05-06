enum MessageSender {
  user,
  ai,
}

class Message {
  final String id;
  final String text;
  final MessageSender sender;
  final DateTime timestamp;
  final bool isTyping;

  Message({
    required this.id,
    required this.text,
    required this.sender,
    required this.timestamp,
    this.isTyping = false,
  });

  factory Message.user({
    required String id,
    required String text,
  }) {
    return Message(
      id: id,
      text: text,
      sender: MessageSender.user,
      timestamp: DateTime.now(),
    );
  }

  factory Message.ai({
    required String id,
    required String text,
  }) {
    return Message(
      id: id,
      text: text,
      sender: MessageSender.ai,
      timestamp: DateTime.now(),
    );
  }

  factory Message.typing({
    required String id,
  }) {
    return Message(
      id: id,
      text: '',
      sender: MessageSender.ai,
      timestamp: DateTime.now(),
      isTyping: true,
    );
  }

  Message copyWith({
    String? text,
    MessageSender? sender,
    DateTime? timestamp,
    bool? isTyping,
  }) {
    return Message(
      id: id,
      text: text ?? this.text,
      sender: sender ?? this.sender,
      timestamp: timestamp ?? this.timestamp,
      isTyping: isTyping ?? this.isTyping,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'text': text,
      'sender': sender.name,
      'timestamp': timestamp.toIso8601String(),
      'isTyping': isTyping,
    };
  }

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['id'],
      text: json['text'],
      sender: MessageSender.values.firstWhere(
        (e) => e.name == json['sender'],
        orElse: () => MessageSender.ai,
      ),
      timestamp: DateTime.parse(json['timestamp']),
      isTyping: json['isTyping'] ?? false,
    );
  }

  bool get isUser => sender == MessageSender.user;
  bool get isAI => sender == MessageSender.ai;
}