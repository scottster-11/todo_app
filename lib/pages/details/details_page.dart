import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:todo_app/data/model/todo.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:timezone/timezone.dart' as tz;

final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

class DetailsPage extends StatefulWidget {
  const DetailsPage({
    super.key,
    required this.todo
    });

  final Todo todo;

  @override
  State<DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  DateTime? _selectedDueDate;
  bool _isPriority = false;

  @override
  void initState() {
    super.initState();
    // Initialize with existing dueAt if available
    if (widget.todo.dueAt != null) {
      _selectedDueDate = widget.todo.dueAt!.toDate();
    }
    // Initialize priority state
    _isPriority = widget.todo.priority ?? false;
  }

Future<void> _scheduleNotification(
    String todoId,
    DateTime dueDate,
    String text,
  ) async {
    final tzDateTime = tz.TZDateTime.from(dueDate, tz.local);
    await flutterLocalNotificationsPlugin.zonedSchedule(
      todoId.hashCode,
      'Task due',
      text,
      tzDateTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'general_channel',
          'General Notifications',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexact,
      matchDateTimeComponents: DateTimeComponents.dateAndTime,
    );
  }

Future<void> _initializeNotifications() async {
    final initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
    final InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );
    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
    );
  }

void _showPermissionDeniedSnackbar(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'You need to enable notifications to set due date.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white),
        ),
        backgroundColor: Colors.redAccent,
        duration: Duration(seconds: 10),
        action: SnackBarAction(
          label: 'Open Settings',
          textColor: Colors.white,
          onPressed: () {
            AppSettings.openAppSettings(
              type: AppSettingsType.notification,
            );
          },
        ),
      ),
    );
}

  Future<void> _selectDateTime(BuildContext context) async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDueDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );

    if (pickedDate != null && context.mounted) {
      final TimeOfDay? pickedTime = await showTimePicker(
        context: context,
        initialTime: _selectedDueDate != null 
            ? TimeOfDay.fromDateTime(_selectedDueDate!)
            : TimeOfDay.now(),
      );

      if (pickedTime != null) {
        final DateTime fullDateTime = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
          pickedTime.hour,
          pickedTime.minute,
        );

        setState(() {
          _selectedDueDate = fullDateTime;
        });

        // Update Firebase
        await _updateDueDate(fullDateTime);
      }
    }
  }

Future<bool> _requestNotificationPermission() async {
    final isGranted = await flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission() ??
        false;
    return isGranted;
  }

  Future<void> _updateDueDate(DateTime dueDate) async {
    try {
      final isGranted = await _requestNotificationPermission();

      if (!isGranted) {
                        _showPermissionDeniedSnackbar(context);
                        return;
                      }

      await _initializeNotifications();
      await _scheduleNotification(
                        widget.todo.reference.id,
                        dueDate,
                        widget.todo.text ?? '',
                      );
      await widget.todo.reference.update({
        'dueAt': Timestamp.fromDate(dueDate),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Due date updated successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating due date: $e')),
        );
      }
    }
  }

  Future<void> _clearDueDate() async {
    try {
      await widget.todo.reference.update({
        'dueAt': FieldValue.delete(),
      });
      setState(() {
        _selectedDueDate = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Due date cleared')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error clearing due date: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title:  Text(widget.todo.text ?? ''),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Due Date',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.calendar_today),
                  title: Text(
                    _selectedDueDate != null
                        ? '${_selectedDueDate!.month}/${_selectedDueDate!.day}/${_selectedDueDate!.year} at ${_selectedDueDate!.hour.toString().padLeft(2, '0')}:${_selectedDueDate!.minute.toString().padLeft(2, '0')}'
                        : 'No due date set',
                  ),
                  trailing: _selectedDueDate != null
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: _clearDueDate,
                        )
                      : null,
                  onTap: () => _selectDateTime(context),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: CheckboxListTile(
                  secondary: const Icon(Icons.priority_high),
                  title: const Text('High Priority'),
                  value: _isPriority,
                  onChanged: (value) async {
                    if (value == null) return;
                    setState(() => _isPriority = value);
                    try {
                      await widget.todo.reference.update({'priority': value});
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(value ? 'Marked as high priority' : 'Priority removed')),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error updating priority: $e')),
                        );
                      }
                    }
                  },
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _selectDateTime(context),
                icon: const Icon(Icons.edit_calendar),
                label: Text(_selectedDueDate != null ? 'Change Due Date' : 'Set Due Date'),
              ),
            ],
          ),
        ),
    );

  }
}