import 'package:flutter/material.dart';

import '../meter/meter_controller.dart';
import 'kilo_locale.dart';
import 'kilo_ui.dart';

class LanguageButton extends StatelessWidget {
  final MeterController controller;
  const LanguageButton({super.key, required this.controller});

  Future<void> _open(BuildContext context) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: KiloColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: KiloColors.line),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(Icons.public_rounded, color: KiloColors.amber),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: KText(
                        'Choose language',
                        size: 22,
                        weight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close, color: KiloColors.text),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    for (final (code, flag, label) in [
                      ('my', '🇲🇲', 'မြန်မာ'),
                      ('en', '🇬🇧', 'English'),
                    ]) ...[
                      if (code == 'en') const SizedBox(width: 12),
                      Expanded(
                        child: Semantics(
                          selected: controller.settings['language'] == code,
                          child: KTap(
                            onTap: () => Navigator.of(dialogContext).pop(code),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 90),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: KiloColors.raised,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: controller.settings['language'] == code
                                      ? KiloColors.amber
                                      : KiloColors.line,
                                  width: 2,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    flag,
                                    style: const TextStyle(fontSize: 25),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    label,
                                    style: const TextStyle(
                                      color: KiloColors.text,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (selected != null && selected != controller.settings['language']) {
      await controller.updateSettings({'language': selected});
    }
  }

  @override
  Widget build(BuildContext context) => Tooltip(
    message: KiloLocale.translate(context, 'Choose language'),
    child: KTap(
      label: KiloLocale.translate(context, 'Choose language'),
      onTap: () => _open(context),
      child: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: KiloColors.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: KiloColors.line),
        ),
        child: const Icon(
          Icons.public_rounded,
          color: KiloColors.text,
          size: 24,
        ),
      ),
    ),
  );
}
