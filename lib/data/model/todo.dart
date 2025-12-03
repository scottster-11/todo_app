import 'package:cloud_firestore/cloud_firestore.dart';


class Todo {
  final DocumentReference reference;
  final String? text;
  final String? description;
  final String? userId;
  final Timestamp? createdAt;
  final Timestamp? completedAt;
  final Timestamp? dueAt;
  final bool? priority;
  final int? colorValue;
  final String? categoryId;

  const Todo({
    required this.reference,
    required this.text,
    this.description,
    required this.userId,
    required this.createdAt,
    this.completedAt,
    this.dueAt,
    this.priority,
    this.colorValue,
    this.categoryId,
  });

  factory Todo.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Todo(
      reference: doc.reference,
      text: data['text'] as String?,
      description: data['description'] as String?,
      userId: data['userId'] as String?,
      createdAt: data['createdAt'] as Timestamp?,
      completedAt: data['completedAt'] as Timestamp?,
      dueAt: data['dueAt'] as Timestamp?,
      priority: data['priority'] as bool?,
      colorValue: data['colorValue'] as int?,
      categoryId: data['categoryId'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'text': text,
      if (description != null) 'description': description,
      'userId': userId,
      'createdAt': createdAt,
      if (completedAt != null) 'completedAt': completedAt,
      if (dueAt != null) 'dueAt': dueAt,
      if (priority != null) 'priority': priority,
      if (colorValue != null) 'colorValue': colorValue,
      if (categoryId != null) 'categoryId': categoryId,
    };
  }
}
