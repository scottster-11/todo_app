import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../data/model/todo.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _controller = TextEditingController();
  bool _isLoading = false;

  Future<void> _addTodo() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance.collection('todos').add({
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
        'userId': FirebaseAuth.instance.currentUser?.uid,
      });
      _controller.clear();
      // ...existing code...
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home Page'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign Out',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: userId == null
            ? const Center(child: Text('Not signed in'))
            : StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('todos')
                    .where('userId', isEqualTo: userId)
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: SelectableText('Error: ${snapshot.error}'));
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Center(child: Text('No todos yet'));
                  }
                  final todos = snapshot.data!.docs
                      .map((doc) => MapEntry(doc, Todo.fromFirestore(doc)))
                      .toList();
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: 80),
                      reverse: false,
                      itemCount: todos.length,
                      itemBuilder: (context, index) {
                        final doc = todos[index].key;
                        final todo = todos[index].value;
                        final isCompleted = todo.completedAt != null;
                        return InkWell(
                          onTap: () async {
                            if (!isCompleted) {
                              await doc.reference.update({
                                'completedAt': FieldValue.serverTimestamp(),
                              });
                            } else {
                              await doc.reference.update({
                                'completedAt': FieldValue.delete(),
                              });
                            }
                          },
                          child: ListTile(
                            leading: Checkbox(
                              value: isCompleted,
                              activeColor: Colors.deepPurple,
                              onChanged: null, // Disable direct tap on checkbox
                            ),
                            title: Text(
                              todo.text ?? '',
                              style: isCompleted
                                  ? const TextStyle(
                                      decoration: TextDecoration.lineThrough,
                                      color: Colors.grey,
                                    )
                                  : null,
                            ),
                            subtitle: todo.createdAt != null
                                ? Text(
                                    DateFormat.yMMMd().format(todo.createdAt!.toDate().toLocal())
                                  )
                                : null,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.grey),
                                  tooltip: 'Delete',
                                  onPressed: () async {
                                    await doc.reference.delete();
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                          // ...existing code...
                      },
                    ),
                  );
                },
              ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                decoration: const InputDecoration(
                  labelText: 'Todo Title',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _addTodo(),
              ),
            ),
            const SizedBox(width: 8),
            _isLoading
                ? const SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: CircularProgressIndicator(color: Colors.blue, strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.add, size: 32),
                    color: Colors.deepPurple,
                    onPressed: _addTodo,
                    tooltip: 'Add Todo',
                  ),
          ],
        ),
      ),
    );
  }
}