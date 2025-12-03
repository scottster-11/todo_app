import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:todo_app/data/model/todo.dart';
import 'package:todo_app/data/model/subtask.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';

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
  bool _notificationsEnabled = false;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _subtaskController = TextEditingController();

  final TextEditingController _linkController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  
  bool _isEditingName = false;
  bool _isDescriptionExpanded = false;
  bool _isSubtasksExpanded = false;
  bool _isLinksExpanded = false;

  // Available colors for tasks with their names
  final Map<String, Color> _availableColors = {
    'Red': const Color(0xFFFF5252),
    'Blue': const Color(0xFF2196F3),
    'Green': const Color(0xFF4CAF50),
    'Orange': const Color(0xFFFF9800),
    'Purple': const Color(0xFF9C27B0),
  };

  String? _selectedCategoryId;

  Future<void> _createCategory(String name, Color color) async {
    final categories = FirebaseFirestore.instance.collection('categories');
    final doc = await categories.add({
      'name': name.trim(),
      'colorValue': color.value,
      'createdAt': Timestamp.now(),
    });
    setState(() {
      _selectedCategoryId = doc.id;
    });
    await widget.todo.reference.update({
      'categoryId': doc.id,
      'colorValue': color.value,
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Category created and assigned')),
      );
    }
  }

  Future<void> _assignCategory(String? categoryId, int? colorValue) async {
    setState(() {
      _selectedCategoryId = categoryId;
    });
    await widget.todo.reference.update({
      if (categoryId == null) 'categoryId': FieldValue.delete() else 'categoryId': categoryId,
      if (colorValue == null) 'colorValue': FieldValue.delete() else 'colorValue': colorValue,
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(categoryId == null ? 'Category removed' : 'Category updated')),
      );
    }
  }

  Future<void> _showCreateCategoryDialog() async {
    final TextEditingController nameController = TextEditingController();
    Color? selectedDialogColor;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Create New Category'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Category Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Color>(
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'Select a color',
                ),
                items: _availableColors.entries.map((entry) {
                  return DropdownMenuItem<Color>(
                    value: entry.value,
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: entry.value,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.grey),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(entry.key),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (c) => selectedDialogColor = c,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty || selectedDialogColor == null) return;
                Navigator.of(ctx).pop();
                await _createCategory(name, selectedDialogColor!);
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
    nameController.dispose();
  }

  Future<void> _showEditCategoriesDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Edit Categories'),
          content: SizedBox(
            width: double.maxFinite,
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('categories')
                  .orderBy('createdAt')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text('Error: ${snapshot.error}');
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(
                    child: Text('No categories yet. Create one to get started!'),
                  );
                }
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final name = doc['name'] as String? ?? 'Unnamed';
                    final colorValue = doc['colorValue'] as int?;
                    final color = colorValue != null ? Color(colorValue) : Colors.grey;
                    
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.grey),
                          ),
                        ),
                        title: Text(name),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 20),
                              onPressed: () async {
                                await _showEditCategoryDialog(doc.id, name, color);
                              },
                              tooltip: 'Edit',
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, size: 20),
                              onPressed: () async {
                                await _deleteCategory(doc.id);
                              },
                              tooltip: 'Delete',
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showEditCategoryDialog(String categoryId, String currentName, Color currentColor) async {
    final TextEditingController nameController = TextEditingController(text: currentName);
    Color? selectedDialogColor = currentColor;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Edit Category'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Category Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Color>(
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'Select a color',
                    ),
                    value: selectedDialogColor,
                    items: _availableColors.entries.map((entry) {
                      return DropdownMenuItem<Color>(
                        value: entry.value,
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: entry.value,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.grey),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(entry.key),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (c) {
                      setState(() {
                        selectedDialogColor = c;
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final name = nameController.text.trim();
                    if (name.isEmpty || selectedDialogColor == null) return;
                    Navigator.of(ctx).pop();
                    await _updateCategory(categoryId, name, selectedDialogColor!);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
    nameController.dispose();
  }

  Future<void> _updateCategory(String categoryId, String name, Color color) async {
    try {
      await FirebaseFirestore.instance.collection('categories').doc(categoryId).update({
        'name': name,
        'colorValue': color.value,
      });
      // Update todos that use this category
      final todosQuery = await FirebaseFirestore.instance
          .collection('todos')
          .where('categoryId', isEqualTo: categoryId)
          .get();
      for (final doc in todosQuery.docs) {
        await doc.reference.update({'colorValue': color.value});
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Category updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating category: $e')),
        );
      }
    }
  }

  Future<void> _deleteCategory(String categoryId) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Delete Category'),
          content: const Text('Are you sure you want to delete this category? Tasks using this category will have it removed.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    
    if (shouldDelete != true) return;
    
    try {
      // Remove category from todos
      final todosQuery = await FirebaseFirestore.instance
          .collection('todos')
          .where('categoryId', isEqualTo: categoryId)
          .get();
      for (final doc in todosQuery.docs) {
        await doc.reference.update({
          'categoryId': FieldValue.delete(),
          'colorValue': FieldValue.delete(),
        });
      }
      // Delete the category
      await FirebaseFirestore.instance.collection('categories').doc(categoryId).delete();
      if (mounted) {
        setState(() {
          if (_selectedCategoryId == categoryId) {
            _selectedCategoryId = null;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Category deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting category: $e')),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    // Initialize with existing dueAt if available
    if (widget.todo.dueAt != null) {
      _selectedDueDate = widget.todo.dueAt!.toDate();
    }
    // Initialize priority state
    _isPriority = widget.todo.priority ?? false;
    // Initialize category state
    _selectedCategoryId = widget.todo.categoryId;
    // Load notifications enabled state
    _loadNotificationsEnabledState();
    // Initialize name controller
    _nameController.text = widget.todo.text ?? '';
    // Initialize description controller
    _descriptionController.text = widget.todo.description ?? '';
    // Load description expanded state from Firestore
    _loadDescriptionExpandedState();
  }

  Future<void> _loadDescriptionExpandedState() async {
    try {
      final doc = await widget.todo.reference.get();
      final data = doc.data() as Map<String, dynamic>?;
      if (data != null && mounted) {
        setState(() {
          _isDescriptionExpanded = data['isDescriptionExpanded'] as bool? ?? false;
          _isSubtasksExpanded = data['isSubtasksExpanded'] as bool? ?? false;
          _isLinksExpanded = data['isLinksExpanded'] as bool? ?? false;
        });
      }
    } catch (e) {
      // Use default value if error
    }
  }

  Future<void> _loadNotificationsEnabledState() async {
    try {
      final doc = await widget.todo.reference.get();
      final data = doc.data() as Map<String, dynamic>?;
      if (data != null && mounted) {
        setState(() {
          _notificationsEnabled = data['notificationsEnabled'] as bool? ?? false;
        });
      }
    } catch (e) {
      // Use default value if error
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _subtaskController.dispose();
    _linkController.dispose();
    _locationController.dispose();
    super.dispose();
  }
  Future<void> _addLink(String url) async {
    if (url.trim().isEmpty) return;
    try {
      await widget.todo.reference.collection('links').add({
        'url': url.trim(),
        'createdAt': Timestamp.now(),
      });
      _linkController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Link added')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error adding link: $e')),
        );
      }
    }
  }

  Future<void> _deleteLink(DocumentReference reference) async {
    try {
      await reference.delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Link deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting link: $e')),
        );
      }
    }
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
      await widget.todo.reference.update({
        'dueAt': Timestamp.fromDate(dueDate),
      });
      
      // Only schedule notification if notifications are enabled
      if (_notificationsEnabled) {
        final isGranted = await _requestNotificationPermission();
        if (isGranted) {
          await _initializeNotifications();
          await _scheduleNotification(
            widget.todo.reference.id,
            dueDate,
            widget.todo.text ?? '',
          );
        } else {
          _showPermissionDeniedSnackbar(context);
        }
      }
      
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

  Future<void> _showLocationDialog(BuildContext context, String? currentLocation) async {
    final TextEditingController dialogController = TextEditingController(text: currentLocation ?? '');
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Edit Location'),
          content: TextField(
            controller: dialogController,
            decoration: const InputDecoration(
              hintText: 'Enter a location',
              border: OutlineInputBorder(),
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final location = dialogController.text.trim();
                try {
                  if (location.isEmpty) {
                    await widget.todo.reference.update({'location': FieldValue.delete()});
                  } else {
                    await widget.todo.reference.update({'location': location});
                  }
                  if (mounted) {
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(location.isEmpty ? 'Location cleared' : 'Location updated')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error updating location: $e')),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    dialogController.dispose();
  }

  Future<void> _addSubtask(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await widget.todo.reference.collection('subtasks').add({
        'text': text,
        'isCompleted': false,
        'createdAt': Timestamp.now(),
      });
      _subtaskController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subtask added')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error adding subtask: $e')),
        );
      }
    }
  }

  Future<void> _deleteSubtask(DocumentReference reference) async {
    try {
      await reference.delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subtask deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting subtask: $e')),
        );
      }
    }
  }

  Future<void> _toggleSubtaskCompletion(DocumentReference reference, bool isCompleted) async {
    try {
      await reference.update({'isCompleted': !isCompleted});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating subtask: $e')),
        );
      }
    }
  }

  Future<void> _updateSubtaskText(DocumentReference reference, String newText) async {
    if (newText.trim().isEmpty) return;
    try {
      await reference.update({'text': newText});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating subtask: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        // Close editing when tapping outside
        if (_isEditingName) {
          setState(() {
            _isEditingName = false;
          });
        }
      },
      child: Scaffold(
          appBar: AppBar(
            title: const Text('Todo Details'),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // Todo Name & Due Date Section (Combined)
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: _isEditingName
                            ? Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _nameController,
                                      decoration: const InputDecoration(
                                        hintText: 'Enter todo name',
                                        border: InputBorder.none,
                                      ),
                                      maxLines: 1,
                                      autofocus: true,
                                      onChanged: (value) async {
                                        if (value.trim().isEmpty) return;
                                        try {
                                          await widget.todo.reference.update({
                                            'text': value,
                                          });
                                        } catch (e) {
                                          // Silent fail for auto-save
                                        }
                                      },
                                      onSubmitted: (_) {
                                        setState(() {
                                          _isEditingName = false;
                                        });
                                      },
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.check, size: 20),
                                    onPressed: () {
                                      setState(() {
                                        _isEditingName = false;
                                      });
                                    },
                                    tooltip: 'Save',
                                  ),
                                ],
                              )
                            : GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _isEditingName = true;
                                  });
                                },
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.text,
                                  child: StreamBuilder<DocumentSnapshot>(
                                    stream: widget.todo.reference.snapshots(),
                                    builder: (context, snapshot) {
                                      final data = snapshot.data?.data() as Map<String, dynamic>?;
                                      final currentLocation = data != null ? data['location'] as String? : null;
                                      
                                      return Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _nameController.text.isEmpty ? 'Untitled' : _nameController.text,
                                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              MouseRegion(
                                                cursor: SystemMouseCursors.click,
                                                child: GestureDetector(
                                                  onTap: () => _selectDateTime(context),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.calendar_today,
                                                        size: 14,
                                                        color: _selectedDueDate != null
                                                            ? Theme.of(context).colorScheme.primary
                                                            : Colors.grey,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        _selectedDueDate != null
                                                            ? '${_selectedDueDate!.month}/${_selectedDueDate!.day}/${_selectedDueDate!.year} ${_selectedDueDate!.hour.toString().padLeft(2, '0')}:${_selectedDueDate!.minute.toString().padLeft(2, '0')}'
                                                            : 'No due date',
                                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                              color: _selectedDueDate != null
                                                                  ? Theme.of(context).colorScheme.primary
                                                                  : Colors.grey,
                                                              fontStyle: _selectedDueDate == null
                                                                  ? FontStyle.italic
                                                                  : null,
                                                            ),
                                                      ),
                                                      if (_selectedDueDate != null) ...[
                                                        const SizedBox(width: 4),
                                                        MouseRegion(
                                                          cursor: SystemMouseCursors.click,
                                                          child: GestureDetector(
                                                            onTap: () {
                                                              _clearDueDate();
                                                            },
                                                            child: Icon(
                                                              Icons.close,
                                                              size: 14,
                                                              color: Colors.grey.shade600,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              MouseRegion(
                                                cursor: SystemMouseCursors.click,
                                                child: GestureDetector(
                                                  onTap: () => _showLocationDialog(context, currentLocation),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.location_on,
                                                        size: 14,
                                                        color: (currentLocation != null && currentLocation.isNotEmpty)
                                                            ? Theme.of(context).colorScheme.primary
                                                            : Colors.grey,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        (currentLocation != null && currentLocation.isNotEmpty)
                                                            ? currentLocation
                                                            : 'No location',
                                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                              color: (currentLocation != null && currentLocation.isNotEmpty)
                                                                  ? Theme.of(context).colorScheme.primary
                                                                  : Colors.grey,
                                                              fontStyle: (currentLocation == null || currentLocation.isEmpty)
                                                                  ? FontStyle.italic
                                                                  : null,
                                                            ),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                      if (currentLocation != null && currentLocation.isNotEmpty) ...[
                                                        const SizedBox(width: 4),
                                                        MouseRegion(
                                                          cursor: SystemMouseCursors.click,
                                                          child: GestureDetector(
                                                            onTap: () async {
                                                              await widget.todo.reference.update({'location': FieldValue.delete()});
                                                            },
                                                            child: Icon(
                                                              Icons.close,
                                                              size: 14,
                                                              color: Colors.grey.shade600,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              // Description Section
              Card(
                elevation: 2,
                child: Column(
                  children: [
                    InkWell(
                      onTap: () async {
                        setState(() {
                          _isDescriptionExpanded = !_isDescriptionExpanded;
                        });
                        try {
                          await widget.todo.reference.update({
                            'isDescriptionExpanded': _isDescriptionExpanded,
                          });
                        } catch (e) {
                          // Silent fail
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          children: [
                            Icon(
                              Icons.description,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Description',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              _isDescriptionExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.grey,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_isDescriptionExpanded)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                        child: TextField(
                          controller: _descriptionController,
                          decoration: const InputDecoration(
                            hintText: 'Add a description (optional)',
                            border: OutlineInputBorder(),
                          ),
                          maxLines: 5,
                          minLines: 3,
                          onChanged: (value) async {
                            try {
                              await widget.todo.reference.update({
                                'description': value.isEmpty ? FieldValue.delete() : value,
                              });
                            } catch (e) {
                              // Silent fail for auto-save
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Subtasks Section
              Card(
                elevation: 2,
                child: Column(
                  children: [
                    InkWell(
                      onTap: () async {
                        setState(() {
                          _isSubtasksExpanded = !_isSubtasksExpanded;
                        });
                        try {
                          await widget.todo.reference.update({
                            'isSubtasksExpanded': _isSubtasksExpanded,
                          });
                        } catch (e) {
                          // Silent fail
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          children: [
                            Icon(
                              Icons.checklist,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Subtasks',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              _isSubtasksExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.grey,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_isSubtasksExpanded)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                      const SizedBox(height: 0),
                      // Subtask input field
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _subtaskController,
                              decoration: const InputDecoration(
                                hintText: 'Add a subtask',
                                border: OutlineInputBorder(),
                              ),
                              onSubmitted: (value) {
                                _addSubtask(value);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: () {
                              _addSubtask(_subtaskController.text);
                            },
                            icon: const Icon(Icons.add_circle),
                            color: Theme.of(context).colorScheme.primary,
                            iconSize: 32,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Subtasks list
                      StreamBuilder<QuerySnapshot>(
                        stream: widget.todo.reference
                            .collection('subtasks')
                            .orderBy('createdAt')
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Text('Error: ${snapshot.error}');
                          }

                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }

                          final subtasks = snapshot.data?.docs ?? [];

                          if (subtasks.isEmpty) {
                            return Text(
                              'No subtasks yet',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.grey,
                                fontStyle: FontStyle.italic,
                              ),
                            );
                          }

                          return Column(
                            children: subtasks.map((doc) {
                              final subtask = Subtask.fromFirestore(doc);
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  leading: Checkbox(
                                    value: subtask.isCompleted,
                                    onChanged: (value) {
                                      _toggleSubtaskCompletion(
                                        subtask.reference,
                                        subtask.isCompleted,
                                      );
                                    },
                                  ),
                                  title: TextField(
                                    controller: TextEditingController(text: subtask.text),
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                    ),
                                    style: TextStyle(
                                      decoration: subtask.isCompleted
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: subtask.isCompleted
                                          ? Colors.grey
                                          : null,
                                    ),
                                    onSubmitted: (newText) {
                                      _updateSubtaskText(subtask.reference, newText);
                                    },
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () {
                                      _deleteSubtask(subtask.reference);
                                    },
                                  ),
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Links Section
              Card(
                elevation: 2,
                child: Column(
                  children: [
                    InkWell(
                      onTap: () async {
                        setState(() {
                          _isLinksExpanded = !_isLinksExpanded;
                        });
                        try {
                          await widget.todo.reference.update({
                            'isLinksExpanded': _isLinksExpanded,
                          });
                        } catch (e) {
                          // Silent fail
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          children: [
                            Icon(
                              Icons.link,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Links',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              _isLinksExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: Colors.grey,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_isLinksExpanded)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                      const SizedBox(height: 0),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _linkController,
                              decoration: const InputDecoration(
                                hintText: 'Paste a link (https://...)',
                                border: OutlineInputBorder(),
                              ),
                              onSubmitted: (value) {
                                _addLink(value);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: () {
                              _addLink(_linkController.text);
                            },
                            icon: const Icon(Icons.add_circle),
                            color: Theme.of(context).colorScheme.primary,
                            iconSize: 32,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      StreamBuilder<QuerySnapshot>(
                        stream: widget.todo.reference
                            .collection('links')
                            .orderBy('createdAt')
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Text('Error: ${snapshot.error}');
                          }
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          final links = snapshot.data?.docs ?? [];
                          if (links.isEmpty) {
                            return Text(
                              'No links yet',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.grey,
                                fontStyle: FontStyle.italic,
                              ),
                            );
                          }
                          return Column(
                            children: links.map((doc) {
                              final url = doc['url'] as String? ?? '';
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  leading: const Icon(Icons.link),
                                  title: InkWell(
                                    child: Text(
                                      url,
                                      style: const TextStyle(
                                        color: Colors.blue,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                    onTap: () async {
                                      final uri = Uri.tryParse(url);
                                      if (uri != null && uri.isAbsolute) {
                                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                                      }
                                    },
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () {
                                      _deleteLink(doc.reference);
                                    },
                                  ),
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Priority and Notifications Section
              Row(
                children: [
                  Expanded(
                    child: Card(
                      elevation: 2,
                      child: CheckboxListTile(
                        secondary: const Icon(Icons.priority_high),
                        title: const Text('Priority'),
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
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Card(
                      elevation: 2,
                      child: CheckboxListTile(
                        secondary: const Icon(Icons.notifications),
                        title: const Text('Notify'),
                        value: _notificationsEnabled,
                        onChanged: (value) async {
                          if (value == null) return;
                          
                          // If enabling notifications and there's a due date, request permission
                          if (value && _selectedDueDate != null) {
                            final isGranted = await _requestNotificationPermission();
                            if (!isGranted) {
                              _showPermissionDeniedSnackbar(context);
                              return;
                            }
                            // Schedule notification for existing due date
                            await _initializeNotifications();
                            await _scheduleNotification(
                              widget.todo.reference.id,
                              _selectedDueDate!,
                              widget.todo.text ?? '',
                            );
                          } else if (!value) {
                            // Cancel notification if disabling
                            await flutterLocalNotificationsPlugin.cancel(widget.todo.reference.id.hashCode);
                          }
                          
                          setState(() => _notificationsEnabled = value);
                          try {
                            await widget.todo.reference.update({'notificationsEnabled': value});
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(value ? 'Notifications enabled' : 'Notifications disabled')),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error updating notifications: $e')),
                              );
                            }
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Category Section
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.palette,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Category',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('categories')
                            .orderBy('createdAt')
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Text('Error: ${snapshot.error}');
                          }
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          final docs = snapshot.data?.docs ?? [];
                          final items = <DropdownMenuItem<String?>>[];
                          items.add(const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('No category'),
                          ));
                          if (docs.isEmpty) {
                            items.add(const DropdownMenuItem<String?>(
                              value: '__create__',
                              child: Text('Create new category'),
                            ));
                          } else {
                            for (final d in docs) {
                              final name = d['name'] as String? ?? 'Unnamed';
                              final colorValue = d['colorValue'] as int?;
                              items.add(
                                DropdownMenuItem<String?>(
                                  value: d.id,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: colorValue != null ? Color(colorValue) : Colors.grey,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.grey),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(name),
                                    ],
                                  ),
                                ),
                              );
                            }
                            items.add(const DropdownMenuItem<String?>(
                              value: '__create__',
                              child: Text('Create new category'),
                            ));
                          }

                          return Column(
                            children: [
                              DropdownButtonFormField<String?>(
                                decoration: const InputDecoration(
                                  border: OutlineInputBorder(),
                                  hintText: 'Select a category',
                                ),
                                value: _selectedCategoryId,
                                items: items,
                                onChanged: (value) async {
                                  if (value == '__create__') {
                                    await _showCreateCategoryDialog();
                                    return;
                                  }
                                  if (value == '__edit__') {
                                    await _showEditCategoriesDialog();
                                    return;
                                  }
                                  if (value == null) {
                                    await _assignCategory(null, null);
                                  } else {
                                    final doc = docs.firstWhere((d) => d.id == value);
                                    final colorValue = doc['colorValue'] as int?;
                                    await _assignCategory(value, colorValue);
                                  }
                                },
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () async {
                                    await _showEditCategoriesDialog();
                                  },
                                  icon: const Icon(Icons.edit, size: 18),
                                  label: const Text('Edit categories'),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

  }
}