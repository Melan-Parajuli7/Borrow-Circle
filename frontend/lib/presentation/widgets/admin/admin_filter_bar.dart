import 'package:flutter/material.dart';

import '../../../presentation/widgets/app_widgets.dart';

/// Search + up to two dropdown filters for admin list screens.
///
/// Pass `filterItems: null` to hide a dropdown. Empty values are not sent to
/// the API, mirroring `buildQuery` in the old admin app.
class AdminFilterBar extends StatelessWidget {
  /// Label of the search field.
  final String searchLabel;

  /// Current search text.
  final String search;

  /// Called when the user edits the search field.
  final ValueChanged<String> onSearchChanged;

  /// Controller bound to the search field (owned by the caller).
  final TextEditingController controller;

  /// Label of the first dropdown filter, or null to hide it.
  final String? filterLabel;

  /// Current value of the first dropdown, or null.
  final String? filterValue;

  /// Options of the first dropdown: `value` is sent to the API, `label` is shown.
  final List<AdminFilterOption>? filterItems;

  /// Called when the first dropdown value changes.
  final ValueChanged<String?>? onFilterChanged;

  /// Label of the second dropdown filter, or null to hide it.
  final String? filterLabel2;

  /// Current value of the second dropdown, or null.
  final String? filterValue2;

  /// Options of the second dropdown.
  final List<AdminFilterOption>? filterItems2;

  /// Called when the second dropdown value changes.
  final ValueChanged<String?>? onFilterChanged2;

  /// Label of the submit button.
  final String submitLabel;

  /// Called when the user taps submit.
  final VoidCallback onSubmit;

  const AdminFilterBar({
    super.key,
    required this.searchLabel,
    required this.controller,
    required this.search,
    required this.onSearchChanged,
    this.filterLabel,
    this.filterValue,
    this.filterItems,
    this.onFilterChanged,
    this.filterLabel2,
    this.filterValue2,
    this.filterItems2,
    this.onFilterChanged2,
    this.submitLabel = 'Search',
    required this.onSubmit,
  });

  Widget _dropdown(BuildContext context, {
    required String? label,
    required String? value,
    required List<AdminFilterOption>? items,
    required ValueChanged<String?>? onChanged,
  }) {
    if (items == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
        ],
        DropdownButtonFormField<String>(
          value: value,
          items: items
              .map(
                (item) => DropdownMenuItem(
                  value: item.value,
                  child: Text(item.label),
                ),
              )
              .toList(),
          onChanged: onChanged,
          decoration: const InputDecoration(
            hintText: 'All',
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            isDense: true,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: AppTextField(
                      controller: controller,
                      label: searchLabel,
                      hint: 'Search...',
                      onChanged: onSearchChanged,
                    ),
                  ),
                  if (filterItems != null || filterItems2 != null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _dropdown(
                            context,
                            label: filterLabel,
                            value: filterValue,
                            items: filterItems?.toList(),
                            onChanged: onFilterChanged,
                          ),
                          if (filterLabel2 != null || filterItems2 != null)
                            const SizedBox(height: 10),
                          _dropdown(
                            context,
                            label: filterLabel2,
                            value: filterValue2,
                            items: filterItems2?.toList(),
                            onChanged: onFilterChanged2,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: onSubmit,
                        child: Text(submitLabel),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A single filter option with the value sent to the API.
class AdminFilterOption {
  /// Value sent to the API.
  final String value;

  /// Label shown in the dropdown.
  final String label;

  const AdminFilterOption({required this.value, required this.label});
}
