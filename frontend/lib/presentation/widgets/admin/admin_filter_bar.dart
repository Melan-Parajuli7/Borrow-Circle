import 'package:flutter/material.dart';

/// Search + up to three dropdown filters for admin list screens.
///
/// Pass `filterItems: null` to hide a dropdown. Empty values are not sent to
/// the API. Supports Enter-to-submit, inline clear-search button, and a clean
/// "Clear" action when filters are active.
class AdminFilterBar extends StatefulWidget {
  /// Label / placeholder of the search field.
  final String searchLabel;

  /// Current search text (kept for backwards compatibility).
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

  /// Label of the third dropdown filter, or null to hide it.
  final String? filterLabel3;

  /// Current value of the third dropdown, or null.
  final String? filterValue3;

  /// Options of the third dropdown.
  final List<AdminFilterOption>? filterItems3;

  /// Called when the third dropdown value changes.
  final ValueChanged<String?>? onFilterChanged3;

  /// Label of the submit button.
  final String submitLabel;

  /// Called when the user taps submit or presses Enter in the search box.
  final VoidCallback onSubmit;

  /// Optional callback to reset search & filters.
  final VoidCallback? onClear;

  /// Whether any filter or search is currently active (shows the Clear button).
  final bool hasActiveFilters;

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
    this.filterLabel3,
    this.filterValue3,
    this.filterItems3,
    this.onFilterChanged3,
    this.submitLabel = 'Search',
    required this.onSubmit,
    this.onClear,
    this.hasActiveFilters = false,
  });

  @override
  State<AdminFilterBar> createState() => _AdminFilterBarState();
}

class _AdminFilterBarState extends State<AdminFilterBar> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant AdminFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    required String hint,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      isDense: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    );
  }

  Widget _dropdown(
    BuildContext context, {
    required String? label,
    required String? value,
    required List<AdminFilterOption> items,
    required ValueChanged<String?>? onChanged,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return DropdownButtonFormField<String?>(
      initialValue: value,
      isExpanded: true,
      icon: Icon(
        Icons.keyboard_arrow_down_rounded,
        size: 18,
        color: scheme.onSurfaceVariant,
      ),
      items: [
        DropdownMenuItem<String?>(
          value: null,
          child: Text(
            label != null ? 'All ${label.toLowerCase()}' : 'All',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
          ),
        ),
        ...items.map(
          (item) => DropdownMenuItem<String?>(
            value: item.value,
            child: Text(
              item.label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, color: scheme.onSurface),
            ),
          ),
        ),
      ],
      onChanged: onChanged,
      decoration: _fieldDecoration(
        context,
        hint: label ?? 'All',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasAnyText = widget.controller.text.isNotEmpty;
    final showClear =
        widget.onClear != null &&
        (widget.hasActiveFilters ||
            hasAnyText ||
            widget.filterValue != null ||
            widget.filterValue2 != null ||
            widget.filterValue3 != null);

    final dropdowns = <Widget>[
      if (widget.filterItems != null)
        _dropdown(
          context,
          label: widget.filterLabel,
          value: widget.filterValue,
          items: widget.filterItems!,
          onChanged: widget.onFilterChanged,
        ),
      if (widget.filterItems2 != null)
        _dropdown(
          context,
          label: widget.filterLabel2,
          value: widget.filterValue2,
          items: widget.filterItems2!,
          onChanged: widget.onFilterChanged2,
        ),
      if (widget.filterItems3 != null)
        _dropdown(
          context,
          label: widget.filterLabel3,
          value: widget.filterValue3,
          items: widget.filterItems3!,
          onChanged: widget.onFilterChanged3,
        ),
    ];

    final searchBox = TextFormField(
      controller: widget.controller,
      textInputAction: TextInputAction.search,
      onChanged: widget.onSearchChanged,
      onFieldSubmitted: (_) => widget.onSubmit(),
      style: TextStyle(fontSize: 13.5, color: scheme.onSurface),
      decoration: _fieldDecoration(
        context,
        hint: widget.searchLabel,
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 18,
          color: scheme.onSurfaceVariant,
        ),
        suffixIcon: hasAnyText
            ? IconButton(
                tooltip: 'Clear search',
                icon: Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: scheme.onSurfaceVariant,
                ),
                onPressed: () {
                  widget.controller.clear();
                  widget.onSearchChanged('');
                  widget.onSubmit();
                },
              )
            : null,
      ),
    );

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showClear) ...[
          TextButton.icon(
            onPressed: widget.onClear,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              foregroundColor: scheme.onSurfaceVariant,
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
            label: const Text('Clear'),
          ),
          const SizedBox(width: 8),
        ],
        FilledButton.icon(
          onPressed: widget.onSubmit,
          style: FilledButton.styleFrom(
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          icon: const Icon(Icons.search_rounded, size: 16),
          label: Text(widget.submitLabel),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 3, child: searchBox),
                for (final dd in dropdowns) ...[
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: dd),
                ],
                const SizedBox(width: 10),
                actions,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              searchBox,
              if (dropdowns.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final dd in dropdowns)
                      SizedBox(
                        width: dropdowns.length == 1
                            ? constraints.maxWidth
                            : (constraints.maxWidth - 10) / 2,
                        child: dd,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Align(alignment: Alignment.centerRight, child: actions),
            ],
          );
        },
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
