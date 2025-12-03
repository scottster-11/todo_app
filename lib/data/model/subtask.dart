import 'package:cloud_firestore/cloud_firestore.dart';

class Subtask {
  final DocumentReference reference;
  final String text;
  final bool isCompleted;
  final Timestamp createdAt;

  const Subtask({
    required this.reference,
    required this.text,
    required this.isCompleted,
    required this.createdAt,
  });

  factory Subtask.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Subtask(
      reference: doc.reference,
      text: data['text'] as String? ?? '',
      isCompleted: data['isCompleted'] as bool? ?? false,
      createdAt: data['createdAt'] as Timestamp? ?? Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'text': text,
      'isCompleted': isCompleted,
      'createdAt': createdAt,
    };
  }
}
