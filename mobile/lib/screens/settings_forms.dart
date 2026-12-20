import 'package:flutter/material.dart';

class SettingField {
  final String key;
  final String label;
  final String value;
  final bool number;
  final bool secret;
  final bool required;
  final int? min;
  final int? max;

  const SettingField(
    this.key,
    this.label,
    this.value, {
    this.number = false,
    this.secret = false,
    this.required = false,
    this.min,
    this.max,
  });
}

class SettingsForm extends StatefulWidget {
  final String title;
  final List<SettingField> fields;
  const SettingsForm({super.key, required this.title, required this.fields});

  static Future<Map<String, String>?> show(
    BuildContext context,
    String title,
    List<SettingField> fields,
  ) => showDialog<Map<String, String>>(
    context: context,
    builder: (_) => SettingsForm(title: title, fields: fields),
  );

  @override
  State<SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<SettingsForm> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _values = {
    for (final field in widget.fields)
      field.key: TextEditingController(text: field.value),
  };

  @override
  void dispose() {
    for (final controller in _values.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final field in widget.fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextFormField(
                  controller: _values[field.key],
                  obscureText: field.secret,
                  keyboardType: field.number
                      ? TextInputType.number
                      : TextInputType.text,
                  decoration: InputDecoration(labelText: field.label),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (field.required && text.isEmpty) return 'Required';
                    if (field.number) {
                      final n = int.tryParse(text);
                      if (n == null ||
                          (field.min != null && n < field.min!) ||
                          (field.max != null && n > field.max!)) {
                        return 'Enter a valid number';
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
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, {
              for (final entry in _values.entries)
                entry.key: entry.value.text.trim(),
            });
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}
