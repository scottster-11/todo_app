import 'package:cloud_firestore/cloud_firestore.dart';

class Todo {
  final String text;
  final String userId;
  final Timestamp createdAt;

  const Todo({
    required this.text,
    required this.userId,
    required this.createdAt,
  });

  factory Todo.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Todo(
      text: data['text'] as String,
      userId: data['userId'] as String,
      createdAt: data['createdAt'] as Timestamp,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'text': text,
      'userId': userId,
      'createdAt': createdAt,
    };
  }
}
