import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../data/model/todo.dart';
import '../details/details_page.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late final ValueNotifier<List<Todo>> _selectedEvents;
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  Map<DateTime, List<Todo>> _events = {};
  StreamSubscription<QuerySnapshot>? _todosSubscription;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _selectedEvents = ValueNotifier(_getEventsForDay(_selectedDay!));
    _loadTodos();
  }

  @override
  void dispose() {
    _selectedEvents.dispose();
    _todosSubscription?.cancel();
    super.dispose();
  }

  void _loadTodos() {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    _todosSubscription = FirebaseFirestore.instance
        .collection('todos')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .listen((snapshot) {
      final Map<DateTime, List<Todo>> events = {};
      
      for (var doc in snapshot.docs) {
        final todo = Todo.fromFirestore(doc);
        if (todo.dueAt != null) {
          final dueDate = DateTime(
            todo.dueAt!.toDate().year,
            todo.dueAt!.toDate().month,
            todo.dueAt!.toDate().day,
          );
          
          if (events[dueDate] == null) {
            events[dueDate] = [];
          }
          events[dueDate]!.add(todo);
        }
      }
      
      setState(() {
        _events = events;
        _selectedEvents.value = _getEventsForDay(_selectedDay!);
      });
    });
  }

  List<Todo> _getEventsForDay(DateTime day) {
    final normalizedDay = DateTime(day.year, day.month, day.day);
    return _events[normalizedDay] ?? [];
  }

  void _onDaySelected(DateTime selectedDay, DateTime focusedDay) {
    if (!isSameDay(_selectedDay, selectedDay)) {
      setState(() {
        _selectedDay = selectedDay;
        _focusedDay = focusedDay;
      });
      _selectedEvents.value = _getEventsForDay(selectedDay);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
      ),
      body: Column(
        children: [
          TableCalendar<Todo>(
            firstDay: DateTime.utc(2020, 1, 1),
            lastDay: DateTime.utc(2030, 12, 31),
            focusedDay: _focusedDay,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            calendarFormat: _calendarFormat,
            eventLoader: _getEventsForDay,
            startingDayOfWeek: StartingDayOfWeek.sunday,
            calendarStyle: CalendarStyle(
              outsideDaysVisible: false,
              markerDecoration: const BoxDecoration(
                color: Colors.deepPurple,
                shape: BoxShape.circle,
              ),
              todayDecoration: BoxDecoration(
                color: Colors.deepPurple.withOpacity(0.5),
                shape: BoxShape.circle,
              ),
              selectedDecoration: const BoxDecoration(
                color: Colors.deepPurple,
                shape: BoxShape.circle,
              ),
            ),
            headerStyle: const HeaderStyle(
              formatButtonVisible: true,
              titleCentered: true,
              formatButtonShowsNext: false,
            ),
            onDaySelected: _onDaySelected,
            onFormatChanged: (format) {
              if (_calendarFormat != format) {
                setState(() {
                  _calendarFormat = format;
                });
              }
            },
            onPageChanged: (focusedDay) {
              _focusedDay = focusedDay;
            },
          ),
          const SizedBox(height: 8.0),
          Expanded(
            child: ValueListenableBuilder<List<Todo>>(
              valueListenable: _selectedEvents,
              builder: (context, value, _) {
                if (value.isEmpty) {
                  return const Center(
                    child: Text(
                      'No todos for this day',
                      style: TextStyle(color: Colors.grey),
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: value.length,
                  itemBuilder: (context, index) {
                    final todo = value[index];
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
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8.0),
                          color: todoColor?.withOpacity(0.1),
                        ),
                        child: ListTile(
                          leading: Checkbox(
                            value: isCompleted,
                            activeColor: Colors.deepPurple,
                            onChanged: null,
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
                          subtitle: todo.description != null && todo.description!.isNotEmpty
                              ? Text(
                                  todo.description!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12,
                                  ),
                                )
                              : null,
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
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => DetailsPage(todo: todo),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
