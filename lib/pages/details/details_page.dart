import 'package:flutter/material.dart';
import 'package:todo_app/data/model/todo.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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

  @override
  void initState() {
    super.initState();
    // Initialize with existing dueAt if available
    if (widget.todo.dueAt != null) {
      _selectedDueDate = widget.todo.dueAt!.toDate();
    }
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

  Future<void> _updateDueDate(DateTime dueDate) async {
    try {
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