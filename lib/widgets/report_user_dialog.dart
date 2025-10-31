import 'package:flutter/material.dart';
import 'package:fuetime_app/services/api_service.dart';
import 'dart:developer' as developer;

class ReportUserDialog extends StatefulWidget {
  final String userId;

  const ReportUserDialog({super.key, required this.userId});

  @override
  _ReportUserDialogState createState() => _ReportUserDialogState();
}

class _ReportUserDialogState extends State<ReportUserDialog> {
  final _formKey = GlobalKey<FormState>();
  final _otherReasonController = TextEditingController();
  bool _isSubmitting = false;
  String? _selectedReason;

  final List<String> _reportReasons = [
    'Inappropriate Profile Content',
    'Spam or Scam Behavior',
    'Harassment or Hate Speech',
    'Impersonation or Fake Profile',
    'Other',
  ];

  @override
  void dispose() {
    _otherReasonController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    // Hide keyboard
    FocusScope.of(context).unfocus();

    if (_selectedReason == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a reason for reporting.')),
      );
      return;
    }

    if (_selectedReason == 'Other' && _otherReasonController.text.trim().isEmpty) {
      _formKey.currentState?.validate();
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final reason = _selectedReason == 'Other'
          ? _otherReasonController.text.trim()
          : _selectedReason!;
      
      developer.log('Reporting user ${widget.userId} for reason: $reason');

      final success = await ApiService().reportUser(widget.userId, reason);

      if (mounted) {
        Navigator.of(context).pop(success);
      }
    } catch (e) {
      developer.log('Error reporting user: $e');
      if (mounted) {
        Navigator.of(context).pop(false);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(Icons.flag_outlined, color: theme.colorScheme.error),
          const SizedBox(width: 8),
          const Text('Report User'),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Please select a reason for reporting this user. Your feedback is important to us.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              ..._reportReasons.map((reason) {
                return RadioListTile<String>(
                  title: Text(reason),
                  value: reason,
                  groupValue: _selectedReason,
                  onChanged: (value) {
                    setState(() {
                      _selectedReason = value;
                    });
                  },
                  contentPadding: EdgeInsets.zero,
                  activeColor: theme.primaryColor,
                );
              }).toList(),
              if (_selectedReason == 'Other')
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: TextFormField(
                    controller: _otherReasonController,
                    decoration: const InputDecoration(
                      labelText: 'Please specify',
                      hintText: 'Provide more details...',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 3,
                    autofocus: true,
                    validator: (value) {
                      if (_selectedReason == 'Other') {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please provide a reason.';
                        }
                        if (value.length < 10) {
                          return 'Please provide a more detailed reason (at least 10 characters).';
                        }
                      }
                      return null;
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
      actionsAlignment: MainAxisAlignment.end,
      actionsPadding: const EdgeInsets.fromLTRB(0, 24, 24, 24),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          onPressed: _isSubmitting ? null : _submitReport,
          icon: _isSubmitting
              ? const SizedBox.shrink()
              : const Icon(Icons.send_outlined, size: 18),
          label: _isSubmitting
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text('Submit Report'),
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }
}
