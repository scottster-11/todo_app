import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:todo_app/pages/details/details_page.dart';
import 'package:todo_app/pages/profile/profile_page.dart';
import 'package:todo_app/pages/calendar/calendar_page.dart';
import 'package:todo_app/pages/settings/settings_page.dart';
import '../../data/model/todo.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _todoController = TextEditingController();
  final _searchController = TextEditingController();

  StreamSubscription<List<Todo>>? _serverTodosStream;
  List<Todo> _serverTodos = [];
  List<Todo> _displayTodos = [];
  bool _sortOrderDescending = true;

  void filterTodos() {
    final filter = _searchController.text;
    setState(
      () => _displayTodos = _serverTodos.where((todo) => todo.text?.contains(filter) == true).toList()
        ..sort(
          (a, b) => _sortOrderDescending
              ? (b.createdAt ?? Timestamp.now()).compareTo(a.createdAt ?? Timestamp.now())
              : (a.createdAt ?? Timestamp.now()).compareTo(b.createdAt ?? Timestamp.now()),
        ),
    );
  }

  bool _isLoading = false;

  Future<void> _addTodo() async {
    final text = _todoController.text.trim();
    if (text.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance.collection('todos').add({
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
        'userId': FirebaseAuth.instance.currentUser?.uid,
      });
      _todoController.clear();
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
  void initState() {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final stream = FirebaseFirestore.instance
        .collection('todos')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            return Todo.fromFirestore(doc);
          }).toList(),
        );
    _serverTodosStream = stream.listen((todos) {
      setState(() => _serverTodos = todos);
      filterTodos();
    });
    super.initState();
  }

  @override
  void dispose() {
    _todoController.dispose();
    _searchController.dispose();
    _serverTodosStream?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Veddpa'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today),
            tooltip: 'Calendar',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CalendarPage(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.person),
            tooltip: 'Profile',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ProfilePage(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SettingsPage(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign Out',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Search...',
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                suffixIcon: IconButton(
                  icon: Icon(_sortOrderDescending ? Icons.arrow_downward : Icons.arrow_upward),
                  onPressed: () {
                    setState(() => _sortOrderDescending = !_sortOrderDescending);
                    filterTodos();
                  },
                ),
              ),
              onSubmitted: (_) => _addTodo(),
              onChanged: (value) => filterTodos(),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 80),
              reverse: false,
              itemCount: _displayTodos.length,
              itemBuilder: (context, index) {
                final todo = _displayTodos[index];
                final isCompleted = todo.completedAt != null;
                final todoColor = todo.colorValue != null ? Color(todo.colorValue!) : null;
                return InkWell(
                  onTap: () async {
                    if (!isCompleted) {
                      await todo.reference.update({
                        'completedAt': FieldValue.serverTimestamp(),
                      });
                    } else {
                      await todo.reference.update({
                        'completedAt': FieldValue.delete(),
                      });
                    }
                  },
                  child: Container(
                    decoration: todoColor != null
                        ? BoxDecoration(
                            border: Border(
                              left: BorderSide(
                                color: todoColor,
                                width: 4,
                              ),
                            ),
                            color: todoColor.withOpacity(0.1),
                          )
                        : null,
                    child: ListTile(
                      leading: Checkbox(
                        value: isCompleted,
                        activeColor: Theme.of(context).colorScheme.primary,
                        onChanged: null, // Disable direct tap on checkbox
                      ),
                      title: Row(
                        children: [
                          if (todo.priority == true)
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(
                                Icons.priority_high_outlined,
                                color: Colors.grey,
                                size: 20,
                              ),
                            ),
                          Expanded(
                            child: Text(
                              todo.text ?? '',
                              style: isCompleted
                                  ? const TextStyle(
                                      decoration: TextDecoration.lineThrough,
                                      color: Colors.grey,
                                    )
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (todo.dueAt != null)
                            Row(
                              children: [
                                const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
                                const SizedBox(width: 4),
                                Text(
                                  DateFormat.yMMMd().add_jm().format(todo.dueAt!.toDate().toLocal()),
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey[700]),
                                ),
                              ],
                            ),
                          FutureBuilder<DocumentSnapshot>(
                            future: todo.reference.get(),
                            builder: (context, snapshot) {
                              final data = snapshot.data?.data() as Map<String, dynamic>?;
                              final location = data != null ? data['location'] as String? : null;
                              if (location != null && location.isNotEmpty) {
                                return Row(
                                  children: [
                                    const Icon(Icons.place, size: 16, color: Colors.grey),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        location,
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey[700]),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                );
                              }
                              return const SizedBox.shrink();
                            },
                          ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.grey),
                            tooltip: 'Delete',
                            onPressed: () async {
                              await todo.reference.delete();
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.more_vert, color: Colors.grey),
                            onPressed: ()  {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:(context) => DetailsPage(
                                    todo: todo,
                                  ),
                                )
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                );
                // ...existing code...
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextField(
                    controller: _todoController,
                    decoration: const InputDecoration(
                      labelText: 'Todo Title',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                    ),
                    onSubmitted: (_) => _addTodo(),
                  ),
                ),
                const SizedBox(width: 12),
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
                        color: Theme.of(context).colorScheme.primary,
                        onPressed: _addTodo,
                        tooltip: 'Add Todo',
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
