/// Represents a single message in the offline Smart Advisor chat history.
class ChatMessage {
  final int? id;
  final String sender; // 'user' or 'assistant'
  final String message;
  final String createdAt;

  const ChatMessage({
    this.id,
    required this.sender,
    required this.message,
    required this.createdAt,
  });

  bool get isUser => sender == 'user';

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'sender': sender,
        'message': message,
        'created_at': createdAt,
      };

  factory ChatMessage.fromMap(Map<String, Object?> map) => ChatMessage(
        id: map['id'] as int?,
        sender: (map['sender'] as String?) ?? 'assistant',
        message: (map['message'] as String?) ?? '',
        createdAt: (map['created_at'] as String?) ?? '',
      );
}
