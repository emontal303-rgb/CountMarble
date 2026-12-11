import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Opens a full-screen page on mobile (< 700px) and a large professional
/// dialog on desktop (>= 700px).
Future<void> showResponsiveForm({
  required BuildContext context,
  required String title,
  required IconData icon,
  required List<Widget> fields,
  required Future<void> Function() onSave,
  String saveLabel = 'حفظ البيانات',
}) async {
  final isMobile = MediaQuery.of(context).size.width < 700;

  if (isMobile) {
    await Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (pageCtx) => _MobileFullScreenForm(
          title: title,
          icon: icon,
          fields: fields,
          saveLabel: saveLabel,
          onSave: () async {
            await onSave();
            if (pageCtx.mounted) Navigator.of(pageCtx).pop();
          },
        ),
      ),
    );
  } else {
    await showDialog(
      context: context,
      builder: (dlgCtx) => _DesktopLargeFormDialog(
        title: title,
        icon: icon,
        fields: fields,
        saveLabel: saveLabel,
        onSave: () async {
          await onSave();
          if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
        },
      ),
    );
  }
}

class _MobileFullScreenForm extends StatefulWidget {
  final String title;
  final IconData icon;
  final List<Widget> fields;
  final String saveLabel;
  final Future<void> Function() onSave;

  const _MobileFullScreenForm({
    required this.title,
    required this.icon,
    required this.fields,
    required this.saveLabel,
    required this.onSave,
  });

  @override
  State<_MobileFullScreenForm> createState() => _MobileFullScreenFormState();
}

class _MobileFullScreenFormState extends State<_MobileFullScreenForm> {
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.royalNavy,
        foregroundColor: Colors.white,
        title: Row(
          children: [
            Icon(widget.icon, color: AppTheme.royalGold, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(widget.title, style: const TextStyle(fontSize: 17))),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: _withSpacing(widget.fields, 16),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: _saving
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          try {
                            await widget.onSave();
                          } finally {
                            if (mounted) setState(() => _saving = false);
                          }
                        },
                  icon: _saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check_circle_outline),
                  label: Text(widget.saveLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopLargeFormDialog extends StatefulWidget {
  final String title;
  final IconData icon;
  final List<Widget> fields;
  final String saveLabel;
  final Future<void> Function() onSave;

  const _DesktopLargeFormDialog({
    required this.title,
    required this.icon,
    required this.fields,
    required this.saveLabel,
    required this.onSave,
  });

  @override
  State<_DesktopLargeFormDialog> createState() => _DesktopLargeFormDialogState();
}

class _DesktopLargeFormDialogState extends State<_DesktopLargeFormDialog> {
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 740,
          minWidth: 580,
          maxHeight: screen.height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
              color: AppTheme.royalNavy,
              child: Row(
                children: [
                  Icon(widget.icon, color: AppTheme.royalGold, size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: _withSpacing(widget.fields, 16),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14)),
                    child: const Text('إلغاء'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _saving
                        ? null
                        : () async {
                            setState(() => _saving = true);
                            try {
                              await widget.onSave();
                            } finally {
                              if (mounted) setState(() => _saving = false);
                            }
                          },
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)),
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.save_rounded),
                    label: Text(widget.saveLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<Widget> _withSpacing(List<Widget> items, double gap) {
  final out = <Widget>[];
  for (var i = 0; i < items.length; i++) {
    out.add(items[i]);
    if (i < items.length - 1) out.add(SizedBox(height: gap));
  }
  return out;
}
