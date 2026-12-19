import 'package:flutter/material.dart';

import '../l10n/mobile_strings.dart';

// Stable English identifiers, independent of the app's interface locale.
const serviceSpokenLanguages = <String>[
  'English',
  'Polish',
  'Romanian',
  'Russian',
  'Ukrainian',
  'Bulgarian',
  'Lithuanian',
  'Latvian',
  'Estonian',
  'Czech',
  'Slovak',
  'Hungarian',
  'Spanish',
  'Portuguese',
  'French',
  'German',
  'Italian',
  'Arabic',
  'Turkish',
  'Hindi',
  'Urdu',
  'Punjabi',
  'Bengali',
  'Chinese',
  'Welsh',
];

class ServiceSpokenLanguagePicker extends StatelessWidget {
  const ServiceSpokenLanguagePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.available,
  });
  final String value;
  final ValueChanged<String> onChanged;
  final Set<String>? available;

  @override
  Widget build(BuildContext context) {
    final s = mobileStrings(context);
    final selected = value
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: () async {
            final draft = {...selected};
            final result = await showDialog<Set<String>>(
              context: context,
              builder: (context) => StatefulBuilder(
                builder: (context, setState) => AlertDialog(
                  title: Text(s.servicesLanguages),
                  content: SizedBox(
                    width: 340,
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final language in serviceSpokenLanguages)
                          CheckboxListTile(
                            dense: true,
                            title: Text(
                              language,
                              style: TextStyle(
                                color:
                                    available != null &&
                                        !available!.contains(
                                          language.toLowerCase(),
                                        ) &&
                                        !draft.contains(language)
                                    ? Theme.of(context).disabledColor
                                    : null,
                              ),
                            ),
                            value: draft.contains(language),
                            onChanged: (checked) => setState(() {
                              if (checked == true) {
                                if ([...draft, language].join(', ').length <=
                                    160) {
                                  draft.add(language);
                                }
                              } else {
                                draft.remove(language);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(s.cancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, draft),
                      child: Text(s.save),
                    ),
                  ],
                ),
              ),
            );
            if (result != null) onChanged(result.join(', '));
          },
          icon: const Icon(Icons.language),
          label: Text(s.servicesLanguages),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final language in selected)
              InputChip(
                label: Text(language),
                onDeleted: () =>
                    onChanged(({...selected}..remove(language)).join(', ')),
              ),
          ],
        ),
      ],
    );
  }
}
