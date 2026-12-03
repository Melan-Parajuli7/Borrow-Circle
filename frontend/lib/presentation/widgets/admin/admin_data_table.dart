import 'package:flutter/material.dart';

/// One column of an [AdminDataTable].
///
/// [label] is the header text. [render] turns a row of type [T] into the cell
/// content. [key] is the underlying data key (used for future sorting); only
/// [render] is required.
class AdminDataColumn<T> {
  /// Header text shown above the column.
  final String label;

  /// Turns a row into the cell widget.
  final Widget Function(T row) render;

  /// Underlying data key (defaults to [label] when left out).
  final String key;

  const AdminDataColumn({
    required this.label,
    required this.render,
    this.key = '',
  });
}

/// A simple, theme-aware data table for admin list screens.
///
/// Rows are tappable [InkWell] strips inside a scrolling list, so a screen
/// can navigate to the detail view through [onRowTap]. Renders
/// [emptyMessage] when [rows] is empty and a spinner when [loadingMore].
class AdminDataTable<T> extends StatelessWidget {
  /// The rows to render.
  final List<T> rows;

  /// The columns to render, in order.
  final List<AdminDataColumn<T>> columns;

  /// Message shown when [rows] is empty.
  final String emptyMessage;

  /// Called when a row is tapped, with the row as argument.
  final void Function(T row)? onRowTap;

  /// Whether a "loading more" strip is shown at the bottom.
  final bool loadingMore;

  const AdminDataTable({
    super.key,
    required this.rows,
    required this.columns,
    this.emptyMessage = 'No records yet.',
    this.onRowTap,
    this.loadingMore = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      child: Column(
        children: [
          // Header row.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              border: Border(
                bottom: BorderSide(color: scheme.outlineVariant, width: 1),
              ),
            ),
            child: Row(
              children: [
                for (final column in columns)
                  Expanded(
                    child: Text(
                      column.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
          // Body.
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inbox_outlined,
                          color: scheme.onSurfaceVariant,
                          size: 48,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          emptyMessage,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: rows.length,
                    separatorBuilder: (_, __) =>
                        Divider(color: scheme.outlineVariant, height: 1),
                    itemBuilder: (context, i) {
                      final row = rows[i];
                      return InkWell(
                        onTap: () => onRowTap?.call(row),
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              for (final column in columns)
                                Expanded(
                                  child: column.render(row),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (loadingMore)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
