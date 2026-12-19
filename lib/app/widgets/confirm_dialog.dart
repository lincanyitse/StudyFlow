import 'package:material_ui/material_ui.dart';

/// Asks for confirmation before a destructive action.
Future<bool?> showConfirmDialog({
  required BuildContext context,
  required String title,
  required String content,
  required String confirmLabel,
  required Key confirmKey,
}) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(content),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('取消'),
        ),
        FilledButton(
          key: confirmKey,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}
