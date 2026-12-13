import 'package:flutter/material.dart';
import '../../../../app/widgets/liquid_glass_box.dart';

class QuickCheckinMessageSheet extends StatefulWidget {
  const QuickCheckinMessageSheet({super.key});

  @override
  State<QuickCheckinMessageSheet> createState() =>
      _QuickCheckinMessageSheetState();
}

class _QuickCheckinMessageSheetState extends State<QuickCheckinMessageSheet> {
  final _ctrl = TextEditingController();

  static const _quickChips = [
    'Saya di rumah',
    'Sedang menuju titik kumpul',
    'Sudah di pengungsian',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LiquidGlassBox(
      variant: LiquidGlassVariant.panel,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Tambahkan Pesan Singkat (Opsional)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _quickChips
                  .map(
                    (text) => ActionChip(
                      label: Text(text),
                      onPressed: () => Navigator.pop(context, text),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              maxLength: 140,
              decoration: const InputDecoration(
                hintText: 'Tulis kondisi singkat Anda (maks. 140 karakter)...',
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
              child: const Text('Kirim Pesan Check-In'),
            ),
          ],
        ),
      ),
        ),
      ),
    );
  }
}
