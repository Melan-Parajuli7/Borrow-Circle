import 'package:flutter/material.dart';

/// One column of an [AdminDataTable].
///
/// [label] is the header text. [render] turns a row of type [T] into the cell
/// content. [flex] controls relative width (`1` by default); [alignment]
/// aligns the header & cell horizontally.
class AdminDataColumn<T> {
  /// Header text shown above the column.
  final String label;

  /// Turns a row into the cell widget.
  final Widget Function(T row) render;

  /// Underlying data key (defaults to [label] when left out).
  final String key;

  /// Relative width weight inside the row.
  final int flex;

  /// Horizontal alignment for header and cell content.
  final AlignmentGeometry alignment;

  const AdminDataColumn({
    required this.label,
    required this.render,
    this.key = '',
    this.flex = 1,
    this.alignment = Alignment.centerLeft,
  });
}

/// A responsive, theme-aware data table for admin list and overview screens.
///
/// Renders inside a bordered surface card with an optional [footer] (such as
/// [AdminPager]). Set [shrinkWrap] to `true` when embedding inside a
/// scrollable parent like the dashboard overview.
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

  /// Sizes the table vertically to its rows instead of expanding to fill space.
  final bool shrinkWrap;

  /// Optional footer bar rendered beneath the table (e.g. [AdminPager]).
  final Widget? footer;

  /// Minimum width before horizontal scrolling kicks in.
  final double minWidth;

  const AdminDataTable({
    super.key,
    required this.rows,
    required this.columns,
    this.emptyMessage = 'No records yet.',
    this.onRowTap,
    this.loadingMore = false,
    this.shrinkWrap = false,
    this.footer,
    this.minWidth = 560,
  });

  Widget _buildHeader(BuildContext context, ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer.withValues(alpha: 0.65),
        border: Border(
          bottom: BorderSide(color: scheme.outlineVariant, width: 1),
        ),
      ),
      child: Row(
        children: [
          for (final column in columns)
            Expanded(
              flex: column.flex,
              child: Align(
                alignment: column.alignment,
                child: Text(
                  column.label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: scheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, ColorScheme scheme, T row) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onRowTap != null ? () => onRowTap!(row) : null,
        hoverColor: scheme.primary.withValues(alpha: 0.04),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (final column in columns)
                Expanded(
                  flex: column.flex,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Align(
                      alignment: column.alignment,
                      child: column.render(row),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(ColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.inbox_outlined,
                color: scheme.onSurfaceVariant,
                size: 26,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              emptyMessage,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget tableBody() {
      if (rows.isEmpty) return _buildEmpty(scheme);
      if (shrinkWrap) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(color: scheme.outlineVariant, height: 1),
              _buildRow(context, scheme, rows[i]),
            ],
          ],
        );
      }
      return ListView.separated(
        itemCount: rows.length,
        separatorBuilder: (_, _) =>
            Divider(color: scheme.outlineVariant, height: 1),
        itemBuilder: (context, i) => _buildRow(context, scheme, rows[i]),
      );
    }

    Widget content = LayoutBuilder(
      builder: (context, constraints) {
        final effectiveWidth = constraints.maxWidth.isFinite &&
                constraints.maxWidth < minWidth
            ? minWidth
            : (constraints.maxWidth.isFinite ? constraints.maxWidth : minWidth);

        final inner = SizedBox(
          width: effectiveWidth,
          child: Column(
            mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
            children: [
              _buildHeader(context, scheme),
              if (shrinkWrap) tableBody() else Expanded(child: tableBody()),
            ],
          ),
        );

        if (constraints.maxWidth.isFinite && constraints.maxWidth < minWidth) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: inner,
          );
        }
        return inner;
      },
    );

    final container = Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
        children: [
          if (shrinkWrap) content else Expanded(child: content),
          if (loadingMore)
            LinearProgressIndicator(
              minHeight: 2,
              color: scheme.primary,
              backgroundColor: scheme.surfaceContainer,
            ),
          if (footer != null) ...[
            Divider(color: scheme.outlineVariant, height: 1),
            footer!,
          ],
        ],
      ),
    );

    return container;
  }
}
