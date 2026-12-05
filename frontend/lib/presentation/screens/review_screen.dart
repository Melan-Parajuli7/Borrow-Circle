import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../utils/format.dart';
import '../utils/receipt_export_service.dart';
import '../../core/constants/app_static.dart';
import '../utils/validators.dart';
import '../widgets/app_widgets.dart';
import '../../data/models/loan_model.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/review_viewmodel.dart';

/// Leave a review after the item was returned.
///
/// Both the borrower and the owner can review each other once a loan is
/// completed. The review is published through [ReviewViewModel].
class ReviewScreen extends StatefulWidget {
  final LoanModel loan;
  const ReviewScreen({super.key, required this.loan});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final _comment = TextEditingController();
  int _rating = 5;
  final Set<String> _tags = {};

  static const _tagOptions = ['Easy pickup', 'Great condition', 'Friendly'];
  static const _ratingText = [
    '',
    'Poor',
    'Fair',
    'Good',
    'Very good',
    'Excellent',
  ];

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    final tooLong = Validators.maxLength(_comment.text, 500);
    if (tooLong != null) {
      showSnack(context, tooLong, isError: true);
      return;
    }

    // chips + typed text become one comment
    final parts = <String>[..._tags];
    if (_comment.text.trim().isNotEmpty) parts.add(_comment.text.trim());
    final comment = parts.join('. ');

    final reviewViewModel = context.read<ReviewViewModel>();
    final ok = await reviewViewModel.createReview(
      loanId: widget.loan.id,
      rating: _rating,
      comment: comment.length > 500 ? comment.substring(0, 500) : comment,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      showSnack(context, 'Thanks! Your review was published.');
    } else {
      showSnack(
        context,
        reviewViewModel.error ?? 'Could not publish the review',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final loan = widget.loan;
    final me = context.watch<AuthViewModel>().user?.id;
    final iBorrowed = me == loan.borrowerId;
    final otherName = iBorrowed ? loan.ownerName : loan.borrowerName;
    final busy = context.watch<ReviewViewModel>().isBusy;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Leave a review'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  children: [
                    Container(
                      height: 110,
                      width: 110,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.done_all,
                        color: scheme.primary,
                        size: 46,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const PillTag(text: 'Returned'),
                    const SizedBox(height: 14),
                    Text(
                      'Thanks for sharing.',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Your review helps students borrow confidently.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      child: Row(
                        children: [
                          NetImage(
                            url: AppStatic.imageUrl(loan.itemImage),
                            width: 76,
                            height: 76,
                            radius: 14,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  loan.itemTitle,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: scheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Completed · ${Fmt.range(loan.startDate, loan.endDate)}',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            ReceiptExportService.downloadReturnPdfWithFeedback(
                              context,
                              loan,
                            ),
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: const Text('Download return PDF'),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      iBorrowed
                          ? 'How was borrowing from $otherName?'
                          : 'How was lending to $otherName?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    StarRating(
                      rating: _rating,
                      size: 46,
                      onChanged: (v) => setState(() => _rating = v),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '$_rating out of 5 · ${_ratingText[_rating]}',
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final t in _tagOptions)
                          FilterChip(
                            label: Text(t),
                            selected: _tags.contains(t),
                            onSelected: (v) => setState(
                              () => v ? _tags.add(t) : _tags.remove(t),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppTextField(
                        controller: _comment,
                        label: 'Your review',
                        hint: 'The item was in great condition and pickup was super easy.',
                        maxLines: 3,
                        maxLength: 500,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Maybe later'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: PrimaryButton(
                text: 'Publish Review',
                icon: Icons.send_outlined,
                isLoading: busy,
                onPressed: _publish,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
