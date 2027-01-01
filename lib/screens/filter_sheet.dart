import '../l10n/mobile_strings.dart';
import 'package:flutter/material.dart';

import '../services/job_taxonomy_service.dart';
import '../theme/app_theme.dart';

class FilterResult {
  final String trade;
  final String jobType;
  final double distance;
  final String postcode;

  FilterResult({
    required this.trade,
    required this.jobType,
    required this.distance,
    this.postcode = "",
  });
}

class FilterSheet extends StatefulWidget {
  final FilterResult current;
  final String title;
  final String actionLabel;
  final bool showDistance;

  const FilterSheet({
    super.key,
    required this.current,
    this.title = "Filters",
    this.actionLabel = "Apply filters",
    this.showDistance = false,
  });

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late String trade;
  late String jobType;
  late double distance;
  late final TextEditingController postcodeController;

  final List<String> trades = [
    "All",
    ...JobTaxonomyService.canonicalRoles,
  ];

  @override
  void initState() {
    super.initState();

    trade = widget.current.trade;
    jobType = widget.current.jobType;
    distance = widget.current.distance;
    postcodeController = TextEditingController(text: widget.current.postcode);
  }

  @override
  void dispose() {
    postcodeController.dispose();
    super.dispose();
  }

  void resetFilters() {
    setState(() {
      trade = "All";
      jobType = "All";
      distance = 50;
      postcodeController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(20),
        height: widget.showDistance ? 590 : 390,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// HEADER

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                OutlinedButton(
                  onPressed: resetFilters,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.black87,
                  ),
                  child: Text(mobileStrings(context).reset),
                )
              ],
            ),

            const SizedBox(height: 20),

            /// TRADE

            Text(
              mobileStrings(context).trade,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            DropdownButtonFormField<String>(
              initialValue: trades.contains(trade) ? trade : "All",
              items: trades
                  .map((item) => DropdownMenuItem(
                        value: item,
                        child: Text(
                            item == 'All' ? mobileStrings(context).all : item),
                      ))
                  .toList(),
              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  trade = value;
                });
              },
              decoration: const InputDecoration(
                border: StroykaInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

            /// JOB TYPE

            Text(
              mobileStrings(context).workFormat,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            DropdownButtonFormField<String>(
              initialValue: jobType,
              items: [
                DropdownMenuItem(
                    value: "All", child: Text(mobileStrings(context).all)),
                DropdownMenuItem(
                    value: "hourly",
                    child: Text(mobileStrings(context).daywork)),
                DropdownMenuItem(
                    value: "price", child: Text(mobileStrings(context).price)),
                DropdownMenuItem(
                  value: "negotiable",
                  child: Text(mobileStrings(context).negotiable),
                ),
              ],
              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  jobType = value;
                });
              },
              decoration: const InputDecoration(
                border: StroykaInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

            if (widget.showDistance) ...[
              Text(
                mobileStrings(context).postcode,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: postcodeController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  border: const StroykaInputBorder(),
                  hintText: "SW1A 1AA",
                  helperText: mobileStrings(context).distancePostcodeHelp,
                ),
              ),

              const SizedBox(height: 16),

              /// DISTANCE

              Text(
                mobileStrings(context).distance,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                "${distance.toInt()} miles",
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),

              Slider(
                min: 5,
                max: 50,
                divisions: 9,
                value: distance,
                onChanged: (v) {
                  setState(() {
                    distance = v;
                  });
                },
              ),
            ],

            const Spacer(),

            /// APPLY BUTTON

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(
                    context,
                    FilterResult(
                      trade: trade,
                      jobType: jobType,
                      distance: distance,
                      postcode: postcodeController.text.trim(),
                    ),
                  );
                },
                child: Text(widget.actionLabel == 'Apply filters'
                    ? mobileStrings(context).applyFilters
                    : widget.actionLabel),
              ),
            )
          ],
        ),
      ),
    );
  }
}
