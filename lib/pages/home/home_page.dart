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
  
  // Filter state
  String? _filterCategoryId;
  bool? _filterPriority;
  DateTime? _filterDueBefore;
  bool? _filterCompleted; // null=All, true=Completed, false=Not Completed
  
  // Sort state
  String _sortBy = 'dueDate'; // 'dueDate', 'category', 'priority'

  void filterTodos() {
    final filter = _searchController.text;
    setState(() {
      _displayTodos = _serverTodos
          .where((todo) {
            // Text search filter
            if (!todo.text!.contains(filter)) return false;
            
            // Category filter
            if (_filterCategoryId != null && todo.categoryId != _filterCategoryId) {
              return false;
            }
            
            // Priority filter
            if (_filterPriority != null && (todo.priority ?? false) != _filterPriority) {
              return false;
            }
            
            // Completed filter
            if (_filterCompleted != null) {
              final isCompleted = todo.completedAt != null;
              if (isCompleted != _filterCompleted) return false;
            }
            
            // Due before date filter
            if (_filterDueBefore != null) {
              if (todo.dueAt == null) return false;
              final dueDate = todo.dueAt!.toDate();
              if (!dueDate.isBefore(_filterDueBefore!)) return false;
            }
            
            return true;
          })
          .toList();
      
      // Sort with tiebreakers: priority, then earlier due date, then alphabetical
      _displayTodos.sort((a, b) {
        int cmp;
        
        // Primary sort
        if (_sortBy == 'category') {
          final aCat = a.categoryId ?? '';
          final bCat = b.categoryId ?? '';
          cmp = aCat.compareTo(bCat);
        } else if (_sortBy == 'priority') {
          final aPri = a.priority ?? false;
          final bPri = b.priority ?? false;
          cmp = bPri.toString().compareTo(aPri.toString()); // true before false
        } else { // 'dueDate'
          final aDue = a.dueAt;
          final bDue = b.dueAt;
          if (aDue == null && bDue == null) {
            cmp = 0;
          } else if (aDue == null) {
            cmp = 1; // a after b
          } else if (bDue == null) {
            cmp = -1; // a before b
          } else {
            cmp = aDue.compareTo(bDue);
          }
        }
        
        // Tiebreaker 1: priority (high priority first)
        if (cmp == 0) {
          final aPri = a.priority ?? false;
          final bPri = b.priority ?? false;
          cmp = bPri.toString().compareTo(aPri.toString());
        }
        
        // Tiebreaker 2: due date (earlier first, nulls last)
        if (cmp == 0) {
          final aDue = a.dueAt;
          final bDue = b.dueAt;
          if (aDue == null && bDue == null) {
            cmp = 0;
          } else if (aDue == null) {
            cmp = 1;
          } else if (bDue == null) {
            cmp = -1;
          } else {
            cmp = aDue.compareTo(bDue);
          }
        }
        
        // Tiebreaker 3: alphabetical
        if (cmp == 0) {
          cmp = (a.text ?? '').compareTo(b.text ?? '');
        }
        
        return _sortOrderDescending ? -cmp : cmp;
      });
    });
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

  void _showFilterAndSortMenu(BuildContext context) async {
    String? tempCategoryId = _filterCategoryId;
    bool? tempPriority = _filterPriority;
    DateTime? tempDueBefore = _filterDueBefore;
    bool? tempCompleted = _filterCompleted;
    String tempSortBy = _sortBy;
    bool tempSortOrderDescending = _sortOrderDescending;
    
    await showDialog(
      context: context,
      builder: (ctx) {
        return DefaultTabController(
          length: 2,
          child: StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Column(
                  children: [
                    const Text('Filter & Sort'),
                    const SizedBox(height: 8),
                    TabBar(
                      tabs: [
                        Tab(icon: Icon(Icons.filter_list), text: 'Filter'),
                        Tab(icon: Icon(Icons.sort), text: 'Sort'),
                      ],
                      labelColor: Theme.of(context).colorScheme.primary,
                      unselectedLabelColor: Colors.grey,
                    ),
                  ],
                ),
                content: SizedBox(
                  width: double.maxFinite,
                  height: 400,
                  child: TabBarView(
                    children: [
                      // Filter Tab
                      SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Filter by Category:', style: TextStyle(fontWeight: FontWeight.bold)),
                            StreamBuilder<QuerySnapshot>(
                              stream: FirebaseFirestore.instance.collection('categories').orderBy('createdAt').snapshots(),
                              builder: (context, snapshot) {
                                if (!snapshot.hasData) {
                                  return const Center(child: CircularProgressIndicator());
                                }
                                final categories = snapshot.data!.docs;
                                return Column(
                                  children: [
                                    RadioListTile<String?>(
                                      title: const Text('All'),
                                      value: null,
                                      groupValue: tempCategoryId,
                                      onChanged: (value) {
                                        setDialogState(() => tempCategoryId = value);
                                      },
                                    ),
                                    ...categories.map((doc) {
                                      final name = doc['name'] as String? ?? 'Unnamed';
                                      final colorValue = doc['colorValue'] as int?;
                                      final color = colorValue != null ? Color(colorValue) : Colors.grey;
                                      return RadioListTile<String?>(
                                        title: Row(
                                          children: [
                                            Container(
                                              width: 16,
                                              height: 16,
                                              decoration: BoxDecoration(
                                                color: color,
                                                shape: BoxShape.circle,
                                                border: Border.all(color: Colors.grey),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(name),
                                          ],
                                        ),
                                        value: doc.id,
                                        groupValue: tempCategoryId,
                                        onChanged: (value) {
                                          setDialogState(() => tempCategoryId = value);
                                        },
                                      );
                                    }),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 16),
                            const Text('Filter by Priority:', style: TextStyle(fontWeight: FontWeight.bold)),
                            RadioListTile<bool?>(
                              title: const Text('All'),
                              value: null,
                              groupValue: tempPriority,
                              onChanged: (value) {
                                setDialogState(() => tempPriority = value);
                              },
                            ),
                            RadioListTile<bool?>(
                              title: const Text('High Priority'),
                              value: true,
                              groupValue: tempPriority,
                              onChanged: (value) {
                                setDialogState(() => tempPriority = value);
                              },
                            ),
                            RadioListTile<bool?>(
                              title: const Text('Normal Priority'),
                              value: false,
                              groupValue: tempPriority,
                              onChanged: (value) {
                                setDialogState(() => tempPriority = value);
                              },
                            ),
                            const SizedBox(height: 16),
                            const Text('Filter by Completed:', style: TextStyle(fontWeight: FontWeight.bold)),
                            RadioListTile<bool?>(
                              title: const Text('All'),
                              value: null,
                              groupValue: tempCompleted,
                              onChanged: (value) {
                                setDialogState(() => tempCompleted = value);
                              },
                            ),
                            RadioListTile<bool?>(
                              title: const Text('Completed'),
                              value: true,
                              groupValue: tempCompleted,
                              onChanged: (value) {
                                setDialogState(() => tempCompleted = value);
                              },
                            ),
                            RadioListTile<bool?>(
                              title: const Text('Not Completed'),
                              value: false,
                              groupValue: tempCompleted,
                              onChanged: (value) {
                                setDialogState(() => tempCompleted = value);
                              },
                            ),
                            const SizedBox(height: 16),
                            const Text('Filter by Due Date:', style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tempDueBefore != null
                                        ? 'Due before: ${DateFormat.yMMMd().format(tempDueBefore!)}'
                                        : 'No date filter',
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                                if (tempDueBefore != null)
                                  IconButton(
                                    icon: const Icon(Icons.clear, size: 20),
                                    onPressed: () {
                                      setDialogState(() => tempDueBefore = null);
                                    },
                                    tooltip: 'Clear date',
                                  ),
                              ],
                            ),
                            ElevatedButton.icon(
                              icon: const Icon(Icons.calendar_today),
                              label: const Text('Select Date'),
                              onPressed: () async {
                                final date = await showDatePicker(
                                  context: context,
                                  initialDate: tempDueBefore ?? DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2100),
                                );
                                if (date != null) {
                                  setDialogState(() => tempDueBefore = date);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      // Sort Tab
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Sort By:', style: TextStyle(fontWeight: FontWeight.bold)),
                          RadioListTile<String>(
                            title: const Text('Due Date'),
                            value: 'dueDate',
                            groupValue: tempSortBy,
                            onChanged: (value) {
                              setDialogState(() => tempSortBy = value!);
                            },
                          ),
                          RadioListTile<String>(
                            title: const Text('Category'),
                            value: 'category',
                            groupValue: tempSortBy,
                            onChanged: (value) {
                              setDialogState(() => tempSortBy = value!);
                            },
                          ),
                          RadioListTile<String>(
                            title: const Text('Priority'),
                            value: 'priority',
                            groupValue: tempSortBy,
                            onChanged: (value) {
                              setDialogState(() => tempSortBy = value!);
                            },
                          ),
                          const SizedBox(height: 16),
                          const Text('Sort Order:', style: TextStyle(fontWeight: FontWeight.bold)),
                          SwitchListTile(
                            title: Text(tempSortOrderDescending ? 'Descending' : 'Ascending'),
                            secondary: Icon(tempSortOrderDescending ? Icons.arrow_downward : Icons.arrow_upward),
                            value: tempSortOrderDescending,
                            onChanged: (value) {
                              setDialogState(() => tempSortOrderDescending = value);
                            },
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Tiebreakers: priority → due date → alphabetical',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      setDialogState(() {
                        tempCategoryId = null;
                        tempPriority = null;
                        tempDueBefore = null;
                        tempCompleted = null;
                      });
                    },
                    child: const Text('Clear Filters'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _filterCategoryId = tempCategoryId;
                        _filterPriority = tempPriority;
                        _filterDueBefore = tempDueBefore;
                        _filterCompleted = tempCompleted;
                        _sortBy = tempSortBy;
                        _sortOrderDescending = tempSortOrderDescending;
                      });
                      Navigator.pop(ctx);
                      filterTodos();
                    },
                    child: const Text('Apply'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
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
                  icon: Icon(
                    Icons.tune,
                    color: (_filterCategoryId != null || _filterPriority != null || _filterDueBefore != null || _filterCompleted != null)
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                  onPressed: () => _showFilterAndSortMenu(context),
                  tooltip: 'Filter & Sort',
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
