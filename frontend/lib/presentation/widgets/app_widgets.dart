import 'package:flutter/material.dart';

import 'package:borrowcircle/core/constants/colors.dart';
import 'package:borrowcircle/core/constants/app_static.dart';
import 'package:borrowcircle/presentation/utils/format.dart';
import 'package:borrowcircle/data/models/item_model.dart';

// =====================================================================
//  Reusable building blocks used by many pages.
//  If you want to change how buttons / tags / cards look, change them here.
// =====================================================================

/// App logo used throughout the application.
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 72});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Image.asset(
      'assets/icons/borrowcircle_icon.jpeg',
      width: size,
      height: size,
      errorBuilder: (context, _, _) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: scheme.primary, width: size * 0.09),
        ),
        child: Icon(
          Icons.swap_horiz_rounded,
          color: scheme.secondary,
          size: size * 0.5,
        ),
      ),
    );
  }
}

/// Labelled text box (label above, like the Figma).
class AppTextField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData? suffixIcon;
  final bool isPassword;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;
  final int maxLines;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final bool readOnly;
  final VoidCallback? onTap;

  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.suffixIcon,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.validator,
    this.maxLines = 1,
    this.maxLength,
    this.onChanged,
    this.readOnly = false,
    this.onTap,
  });

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: widget.controller,
          readOnly: widget.readOnly,
          obscureText: widget.isPassword && _hidden,
          keyboardType: widget.keyboardType,
          validator: widget.validator,
          onChanged: widget.onChanged,
          onTap: widget.onTap,
          maxLength: widget.maxLength,
          maxLines: widget.isPassword ? 1 : widget.maxLines,
          decoration: InputDecoration(
            hintText: widget.hint,
            counterText: '',
            suffixIcon: widget.isPassword
                ? IconButton(
                    icon: Icon(
                      _hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: scheme.onSurfaceVariant,
                    ),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  )
                : (widget.suffixIcon == null
                      ? null
                      : Icon(
                          widget.suffixIcon,
                          color: scheme.onSurfaceVariant,
                        )),
          ),
        ),
      ],
    );
  }
}

/// Big green button. Shows a spinner and ignores taps while [isLoading].
class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;

  const PrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? SizedBox(
              height: 22,
              width: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                // The button is filled with the brand colour, so the spinner
                // takes its contrast colour from the scheme.
                color: Theme.of(context).colorScheme.onPrimary,
              ),
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Text(text, maxLines: 1, softWrap: false),
                ],
              ),
            ),
    );
  }
}

/// Small message at the bottom of the screen.
void showSnack(BuildContext context, String message, {bool isError = false}) {
  final scheme = Theme.of(context).colorScheme;
  final bg = isError ? scheme.errorContainer : scheme.primary;
  final fg = isError ? scheme.onErrorContainer : scheme.onPrimary;
  final cleaned = message
      .replaceFirst(RegExp(r'^AppException:\s*'), '')
      .replaceFirst(RegExp(r'\s*\(statusCode:\s*(?:\d+|null)\)\s*$'), '')
      .replaceFirst(RegExp(r'^Exception:\s*'), '')
      .trim();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: isError
              ? BorderSide(color: scheme.error.withValues(alpha: 0.35))
              : BorderSide.none,
        ),
        backgroundColor: bg,
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: isError ? scheme.error : fg,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                cleaned.isNotEmpty ? cleaned : 'Something went wrong.',
                style: TextStyle(
                  color: fg,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}

/// Rounded square back button from the Figma.
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.maybePop(context),
      child: Container(
        height: 48,
        width: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outline),
        ),
        child: Icon(Icons.arrow_back, color: scheme.onSurface),
      ),
    );
  }
}

/// Top bar of every screen: [back button] Title ............ [trailing].
///
/// [reserveStatusBar] pushes the row below the status bar. It is only needed
/// when the header is used as a Scaffold `appBar`: a custom widget gets no
/// automatic status-bar padding the way a real [AppBar] does, so without it
/// the back button sits under the clock. Headers that already live inside a
/// [SafeArea] must leave it `false` or the inset would be applied twice.
class ScreenHeader extends StatelessWidget {
  final String title;
  final bool showBack;
  final Widget? trailing;
  final bool reserveStatusBar;

  const ScreenHeader({
    super.key,
    required this.title,
    this.showBack = true,
    this.trailing,
    this.reserveStatusBar = false,
  });

  /// Height of the header row itself (12 top + 48 button + 8 bottom).
  static const double _rowHeight = 68;

  /// Breathing room between the status bar and the back button.
  static const double statusBarGap = 8;

  /// Height to give a [PreferredSize] when this header is used as a Scaffold
  /// `appBar`. It is computed from the real status-bar inset so the row never
  /// clips on a tall notch and never leaves a dead band on a short one.
  static double appBarHeight(BuildContext context) =>
      _rowHeight + MediaQuery.paddingOf(context).top + statusBarGap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        children: [
          if (showBack) ...[const AppBackButton(), const SizedBox(width: 14)],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );

    if (!reserveStatusBar) return row;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.only(top: statusBarGap),
        child: row,
      ),
    );
  }
}

/// Small square icon button (filter, calendar, bell...).
class SquareIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const SquareIconButton({super.key, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Ink(
        height: 48,
        width: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outline),
        ),
        child: Icon(icon, color: scheme.primary),
      ),
    );
  }
}

/// Small rounded label, e.g. "Peer item".
///
/// [bg] / [fg] default to the brand tint of the active appearance
/// (`primaryContainer` / `primary`). Pass either one when a tag needs a
/// different role — see [StatusColorsX.statusColors] for the status pairs.
class PillTag extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? bg;
  final Color? fg;

  const PillTag({super.key, required this.text, this.icon, this.bg, this.fg});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Ink(
      decoration: BoxDecoration(
        color: bg ?? scheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: fg ?? scheme.primary),
              const SizedBox(width: 5),
            ],
            Text(
              text,
              style: TextStyle(
                color: fg ?? scheme.primary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Status chip for requests and loans ("Pending", "Approved", "On loan"...).
class StatusChip extends StatelessWidget {
  final String status;
  final String? textOverride;
  const StatusChip({super.key, required this.status, this.textOverride});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = Theme.of(context).colorScheme.statusColors(status);
    return PillTag(
      text: textOverride ?? AppStatic.pretty(status),
      bg: bg,
      fg: fg,
    );
  }
}

/// Image from the backend with a placeholder when missing / loading / broken.
class NetImage extends StatelessWidget {
  final String? url;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;

  const NetImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.radius = 14,
    this.fit = BoxFit.cover,
  });

  Widget _placeholder(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      color: scheme.surfaceContainer,
      child: Icon(
        Icons.image_outlined,
        color: scheme.onSurfaceVariant,
        size: 36,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final int targetCacheWidth = width != null && width!.isFinite
        ? (width! * dpr).round()
        : 600;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null
          ? _placeholder(context)
          : Image.network(
              url!,
              width: width,
              height: height,
              fit: fit,
              cacheWidth: targetCacheWidth,
              errorBuilder: (_, __, ___) => _placeholder(context),
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : _placeholder(context),
            ),
    );
  }
}

/// Round profile picture, or the user's initials when there is no picture.
class UserAvatar extends StatelessWidget {
  final String name;
  final String? avatar;
  final double radius;
  const UserAvatar({
    super.key,
    required this.name,
    this.avatar,
    this.radius = 26,
  });

  static String initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final url = AppStatic.avatarUrl(avatar);
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      backgroundImage: url == null ? null : NetworkImage(url),
      child: url == null
          ? Text(
              initialsOf(name),
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
                fontSize: radius * 0.7,
              ),
            )
          : null,
    );
  }
}

/// The "All items | Peer items | Group items" style switch.
class SegmentedTabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  const SegmentedTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => onChanged(i),
                borderRadius: BorderRadius.circular(13),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    // the selected tab reads as the raised surface of the
                    // active appearance, so its label can stay the brand teal
                    color: i == selected
                        ? scheme.surfaceContainerHighest
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: i == selected
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Ready to borrow ............. See all"
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionText;
  final VoidCallback? onAction;
  const SectionHeader({
    super.key,
    required this.title,
    this.actionText,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
        ),
        if (actionText != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(8),
            child: Text(
              actionText!,
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
      ],
    );
  }
}

/// Light green information box with a shield icon.
class InfoBanner extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? bg;
  final Color? fg;
  const InfoBanner({
    super.key,
    required this.text,
    this.icon = Icons.verified_user_outlined,
    this.bg,
    this.fg,
  });

  @override
  Widget build(BuildContext context) {
    // The tint is the brand container of the active appearance, so the banner
    // keeps its tinted look on both a white and a dark page.
    final scheme = Theme.of(context).colorScheme;
    final fill = bg ?? scheme.primaryContainer;
    final accent = fg ?? scheme.primary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: accent, fontSize: 15, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown when a list is empty.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 80,
              width: 80,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: scheme.primary, size: 36),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// Styled inline error message box with optional Retry and Dismiss actions.
class ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;

  const ErrorBanner({
    super.key,
    required this.message,
    this.onRetry,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, color: scheme.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: scheme.onErrorContainer,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: scheme.error,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
              ),
              child: const Text('Retry'),
            ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              icon: Icon(Icons.close, size: 18, color: scheme.onErrorContainer),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              tooltip: 'Dismiss',
            ),
        ],
      ),
    );
  }
}

/// Shown when loading failed. Has a Try again button.
class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorState({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.cloud_off_outlined,
      title: 'Something went wrong',
      message: message,
      action: SizedBox(
        width: 160,
        child: OutlinedButton(
          onPressed: onRetry,
          child: const Text('Try again'),
        ),
      ),
    );
  }
}

/// 5 stars. Pass [onChanged] to make them tappable.
class StarRating extends StatelessWidget {
  final int rating;
  final double size;
  final ValueChanged<int>? onChanged;
  const StarRating({
    super.key,
    required this.rating,
    this.size = 28,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          InkWell(
            onTap: onChanged == null ? null : () => onChanged!(i),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                size: size,
                // the empty stars use the muted slot so they fade into the
                // surface instead of glowing on a dark page
                color: i <= rating ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// Item card used in the Home / See all grids.
class ItemCard extends StatelessWidget {
  final ItemModel item;
  final VoidCallback onTap;
  const ItemCard({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final who = item.isGroupItem ? (item.groupName ?? 'Group') : item.ownerName;
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: scheme.outline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NetImage(
                url: AppStatic.imageUrl(item.imageUrl),
                height: 125,
                width: double.infinity,
                radius: 14,
              ),
              const SizedBox(height: 10),
              PillTag(
                text: item.isFeatured
                    ? (item.sponsorLabel ?? 'Featured')
                    : (item.isExamEssential
                          ? 'Exam pick'
                          : (item.isGroupItem ? 'Group item' : 'Peer item')),
                icon: item.isFeatured
                    ? Icons.star_outline
                    : (item.isExamEssential
                          ? Icons.school_outlined
                          : (item.isGroupItem
                                ? Icons.groups_outlined
                                : Icons.person_outline)),
              ),
              const SizedBox(height: 8),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$who \u00b7 ${item.isOnLoan ? 'On loan' : (item.isAvailable ? 'Available' : 'Unavailable')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  if (item.ownerVerified) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.verified, size: 14, color: scheme.primary),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                item.pickupZone != null && item.pickupZone!.isNotEmpty
                    ? '${item.category ?? 'Other'} \u00b7 ${item.pickupZone}'
                    : (item.category ?? 'Other'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The payment methods the borrower can pick for the deposit / insurance.
///
/// The gateway is mocked for now, so the app only records which method was
/// chosen (`wallet`, `card` or `bank`).
class PaymentMethodOption {
  /// Stored value the API expects.
  final String value;

  /// Label shown in the app.
  final String label;

  /// Short explanation shown under the label.
  final String hint;

  /// Icon of the method.
  final IconData icon;

  const PaymentMethodOption({
    required this.value,
    required this.label,
    required this.hint,
    required this.icon,
  });
}

/// The three payment methods, in the order they are offered.
const kPaymentMethods = <PaymentMethodOption>[
  PaymentMethodOption(
    value: 'wallet',
    label: 'BorrowCircle wallet',
    hint: 'Instant, no extra fee',
    icon: Icons.account_balance_wallet_outlined,
  ),
  PaymentMethodOption(
    value: 'card',
    label: 'Debit / credit card',
    hint: 'Visa, Mastercard, eSewa linked cards',
    icon: Icons.credit_card,
  ),
  PaymentMethodOption(
    value: 'bank',
    label: 'Bank transfer',
    hint: 'Clears in 1-2 working days',
    icon: Icons.account_balance_outlined,
  ),
];

/// Radio list of [kPaymentMethods]. Nothing is selected until the borrower
/// picks one, which is what enables the "Pay now" button.
class PaymentMethodSelector extends StatelessWidget {
  /// Currently selected method value.
  final String? selected;

  /// Called when the borrower taps a method.
  final ValueChanged<String> onChanged;

  /// Optional human label for the currently selected method.
  const PaymentMethodSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RadioGroup<String>(
      groupValue: selected,
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
      child: Column(
        children: [
          for (final method in kPaymentMethods)
            RadioListTile<String>(
              value: method.value,
              activeColor: scheme.primary,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Row(
                children: [
                  Icon(method.icon, color: scheme.primary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      method.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(left: 34),
                child: Text(
                  method.hint,
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A "row" inside a money breakdown: label on the left, amount on the right.
class MoneyRow extends StatelessWidget {
  /// What the row describes.
  final String label;

  /// The amount to show.
  final double amount;

  /// Whether to draw the amount heavier (used for the total).
  final bool emphasize;

  /// Extra line under the label (e.g. "20% of Rs 1,000").
  final String? subtitle;

  /// Colour of the amount, defaults to the normal dark text.
  final Color? amountColor;

  /// Creates a money row.
  const MoneyRow({
    super.key,
    required this.label,
    required this.amount,
    this.emphasize = false,
    this.subtitle,
    this.amountColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: emphasize ? 17 : 15,
                    fontWeight: emphasize ? FontWeight.w800 : FontWeight.w500,
                    color: scheme.onSurface,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            Fmt.money(amount),
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: emphasize ? 18 : 15,
              fontWeight: emphasize ? FontWeight.w800 : FontWeight.w700,
              color:
                  amountColor ??
                  (emphasize ? scheme.onSurface : scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

/// Money input for the pricing section: label on top, currency prefix inside
/// the field, numeric keyboard so a lister can only type amounts.
class PricingField extends StatelessWidget {
  /// Controller holding what the lister typed.
  final TextEditingController controller;

  /// Label shown above the field ("Item Value", "Deposit Amount"...).
  final String label;

  /// Placeholder shown while the field is empty.
  final String hint;

  /// Whether the field is mandatory (adds a `*` to the label).
  final bool required;

  /// Validator, defaults to [Validators.priceField] for optional amounts.
  final String? Function(String?)? validator;

  /// Creates a pricing input.
  const PricingField({
    super.key,
    required this.controller,
    required this.label,
    this.hint = '0',
    this.required = false,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          required ? '$label *' : '$label (optional)',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            prefixText: '${AppStatic.currencySymbol} ',
          ),
        ),
      ],
    );
  }
}

/// The lister's prices of one item, shown on the item details page.
///
/// Reads as "Free to borrow" when the lister set no prices at all.
class ItemPricingCard extends StatelessWidget {
  /// The item whose prices are shown.
  final ItemModel item;

  /// Creates the pricing summary of [item].
  const ItemPricingCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (item.isFree) {
      return AppCard(
        child: Row(
          children: [
            Icon(Icons.volunteer_activism_outlined, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Free to borrow',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.payments_outlined, color: scheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Pricing',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _row(
            context,
            'Per day',
            item.perDayCharge,
            subtitle: item.perDayCharge > 0
                ? 'Rent for every day the item is out'
                : 'Not set',
          ),
          _row(
            context,
            'Deposit',
            item.depositAmount,
            subtitle: item.depositAmount > 0
                ? 'Refundable when the item comes back'
                : 'Not set',
          ),
          _row(
            context,
            'Insurance',
            item.insuranceAmount,
            subtitle: item.insuranceAmount > 0
                ? 'One-time fee, covers damage while the item is out'
                : 'Not set',
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    double amount, {
    required String subtitle,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final set = amount > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            set ? Fmt.money(amount) : '\u2014',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: set ? scheme.onSurface : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// What a borrower pays for the picked dates: deposit + rental + insurance.
///
/// Shown on the request screen while the dates are chosen, with the same
/// numbers the backend freezes on the loan once the request is approved.
class CostEstimateCard extends StatelessWidget {
  /// The breakdown to show.
  final PricingEstimate estimate;

  /// Creates a cost estimate card for [estimate].
  const CostEstimateCard({super.key, required this.estimate});

  /// Short line under the insurance amount, describing how it is charged.
  static String _insuranceSubtitle(PricingEstimate e) {
    switch (e.insuranceBasis) {
      case 'per_day':
        return 'Charged for each of the ${Fmt.daysText(e.days)}';
      case 'per_week':
        return 'Charged per week, rounded up';
      default:
        return 'One-time fee, covers damage while the item is out';
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final e = estimate;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calculate_outlined, color: scheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Estimated costs',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const Spacer(),
              Text(
                Fmt.daysText(e.days),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          MoneyRow(
            label: 'Deposit',
            amount: e.depositAmount,
            subtitle: e.depositAmount > 0 ? 'Refundable when returned' : null,
          ),
          MoneyRow(
            label: 'Rental',
            amount: e.rentalTotal,
            subtitle: e.rentalTotal > 0
                ? '${Fmt.money(e.rentalTotal)} for ${Fmt.daysText(e.days)}'
                : 'No per-day charge set',
          ),
          MoneyRow(
            label: 'Insurance',
            amount: e.insuranceAmount,
            subtitle: _insuranceSubtitle(e),
          ),
          Divider(color: scheme.outline),
          MoneyRow(
            label: 'Total due',
            amount: e.totalAmount,
            emphasize: true,
          ),
        ],
      ),
    );
  }
}

/// White bordered box with rounded corners. Used for most cards.
///
/// The default card colour follows the theme, so the same widget looks right
/// in light and dark: light uses the Figma white card on the light grey page,
/// dark uses the raised dark surface. Only the extracted tints (e.g. the
/// handover code panel) keep their own explicit colour.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        decoration: BoxDecoration(
          color: color ?? scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor ?? scheme.outline),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
