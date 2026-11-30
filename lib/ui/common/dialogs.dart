import 'package:material_ui/material_ui.dart';

/// Single-field text prompt (new playlist, rename). Returns null on cancel.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  required String action,
  String initial = '',
  String hint = '',
}) => showDialog<String>(
  context: context,
  builder: (_) =>
      _TextPrompt(title: title, action: action, initial: initial, hint: hint),
);

/// Owns its TextEditingController so it's disposed only when the dialog is
/// gone (disposing on pop crashed: the closing animation still uses it).
class _TextPrompt extends StatefulWidget {
  const _TextPrompt({
    required this.title,
    required this.action,
    required this.initial,
    required this.hint,
  });
  final String title, action, initial, hint;

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(hintText: widget.hint),
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: Text(widget.action),
      ),
    ],
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
