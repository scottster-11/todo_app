import 'package:cloud_firestore/cloud_firestore.dart';


class Todo {
  final DocumentReference reference;
  final String? text;
  final String? userId;
  final Timestamp? createdAt;
  final Timestamp? completedAt;
  final Timestamp? dueAt;
  final bool? priority;

  const Todo({
    required this.reference,
    required this.text,
    required this.userId,
    required this.createdAt,
    this.completedAt,
    this.dueAt,
    this.priority,
  });

  factory Todo.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Todo(
      reference: doc.reference,
      text: data['text'] as String?,
      userId: data['userId'] as String?,
      createdAt: data['createdAt'] as Timestamp?,
      completedAt: data['completedAt'] as Timestamp?,
      dueAt: data['dueAt'] as Timestamp?,
      priority: data['priority'] as bool?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'text': text,
      'userId': userId,
      'createdAt': createdAt,
      if (completedAt != null) 'completedAt': completedAt,
      if (dueAt != null) 'dueAt': dueAt,
      if (priority != null) 'priority': priority,
    };
  }
}
