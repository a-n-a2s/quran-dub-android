// حوار سؤال قصير بحقل نص واحد (عدد أيام الختمة، هدف التسبيح، اسم القالب).
//
// يوم 14 (خطأ من جوال أنس): كانت الشاشات تنشئ TextEditingController وتحذفه
// مباشرة بعد ما يرجع showDialog، والحوار لسا بيختفي بالحركة والحقل لسا مبني
// ومربوط فيه. هذا كان يطلع شاشة حمرا ('_dependents.isEmpty')، ويخرّب شجرة
// الواجهة، فيطلع بعدها خطأ ثاني عند تغيير الداكن/الفاتح ("really is our
// descendant"). الآن الحوار نفسه يملك الحقل ويحذفه لما ينشال فعلًا.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';

/// يسأل بحقل نص واحد ويرجع النص (أو null عند الإلغاء).
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String initial = '',
  String? hint,
  bool digitsOnly = false,
  bool filledSave = false,
  Key? fieldKey,
  Key? saveKey,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextPromptDialog(
      title: title,
      initial: initial,
      hint: hint,
      digitsOnly: digitsOnly,
      filledSave: filledSave,
      fieldKey: fieldKey,
      saveKey: saveKey,
    ),
  );
}

/// مثل [showTextPrompt] لكن لعدد صحيح (أرقام فقط).
Future<int?> showNumberPrompt(
  BuildContext context, {
  required String title,
  required int initial,
  Key? fieldKey,
  Key? saveKey,
}) async {
  final r = await showTextPrompt(context,
      title: title, initial: '$initial', digitsOnly: true, fieldKey: fieldKey, saveKey: saveKey);
  return r == null ? null : int.tryParse(r);
}

class _TextPromptDialog extends StatefulWidget {
  final String title;
  final String initial;
  final String? hint;
  final bool digitsOnly;
  final bool filledSave;
  final Key? fieldKey;
  final Key? saveKey;
  const _TextPromptDialog({
    required this.title,
    required this.initial,
    required this.hint,
    required this.digitsOnly,
    required this.filledSave,
    required this.fieldKey,
    required this.saveKey,
  });

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);
  bool _closing = false;

  @override
  void dispose() {
    // هون الحوار انشال من الشاشة كليًا، فآمن نحذف الحقل.
    _c.dispose();
    super.dispose();
  }

  void _close([String? value]) {
    if (_closing) return; // ضغطتين ورا بعض (زر + Enter) ما بيسكّروا شاشتين.
    _closing = true;
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final save = widget.filledSave
        ? FilledButton(key: widget.saveKey, onPressed: () => _close(_c.text), child: Text(context.tr('common.save')))
        : TextButton(key: widget.saveKey, onPressed: () => _close(_c.text), child: Text(context.tr('common.save')));
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: widget.fieldKey,
        controller: _c,
        autofocus: true,
        keyboardType: widget.digitsOnly ? TextInputType.number : null,
        inputFormatters: widget.digitsOnly ? [FilteringTextInputFormatter.digitsOnly] : null,
        decoration: widget.hint == null ? null : InputDecoration(hintText: widget.hint),
        onSubmitted: (v) => _close(v),
      ),
      actions: [
        TextButton(onPressed: () => _close(), child: Text(context.tr('common.cancel'))),
        save,
      ],
    );
  }
}
