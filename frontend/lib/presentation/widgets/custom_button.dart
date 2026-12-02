import 'package:flutter/material.dart';

/// Reusable primary button with an optional loading state.
///
/// When [isLoading] is true, the button is disabled and shows a circular
/// progress indicator instead of the [text].
class CustomButton extends StatelessWidget {
  /// Label displayed on the button.
  final String text;

  /// Callback invoked when the button is pressed (ignored while loading).
  final VoidCallback? onPressed;

  /// Whether the button is currently in a loading state.
  final bool isLoading;

  /// Creates a [CustomButton] with the given [text] and optional callbacks.
  const CustomButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Everything (fill, text, spinner) now comes from the ColorScheme, so the
    // button follows the brand palette and both appearances.
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.primaryContainer,
          disabledForegroundColor: scheme.onPrimaryContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
        child: isLoading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(scheme.onPrimary),
                ),
              )
            : Text(
                text,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: scheme.onPrimary,
                ),
              ),
      ),
    );
  }
}
