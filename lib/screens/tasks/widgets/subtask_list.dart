import 'package:flutter/material.dart';

import '../../../models/subtask.dart';

class SubtaskList extends StatefulWidget {
  const SubtaskList({
    super.key,
    required this.items,
    required this.onToggle,
    required this.onAdd,
  });

  final List<Subtask> items;
  final ValueChanged<String> onToggle;
  final ValueChanged<String> onAdd;

  @override
  State<SubtaskList> createState() => _SubtaskListState();
}

class _SubtaskListState extends State<SubtaskList> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in widget.items)
          CheckboxListTile.adaptive(
            value: item.isDone,
            onChanged: (_) => widget.onToggle(item.id),
            title: Text(item.title),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                decoration: const InputDecoration(
                  labelText: 'Nova subtarefa',
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _add,
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ],
    );
  }

  void _add() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      return;
    }

    widget.onAdd(value);
    _controller.clear();
  }
}
