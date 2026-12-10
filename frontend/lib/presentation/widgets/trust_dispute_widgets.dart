import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_static.dart';
import '../../data/models/community_models.dart';
import '../../data/models/loan_model.dart';
import '../viewmodels/community_viewmodel.dart';
import 'app_widgets.dart';

/// Displays a member's verified badges, composite Trust Score, and on-time rate.
class TrustScoreCard extends StatelessWidget {
  final TrustProfile? trust;
  final bool loading;

  const TrustScoreCard({super.key, required this.trust, this.loading = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (loading && trust == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(minHeight: 4),
      );
    }
    if (trust == null) return const SizedBox.shrink();
    final t = trust!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: scheme.primary, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Campus Trust Score',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${t.trustScore} / 100',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              PillTag(
                text: t.isStudentVerified ? 'Student ID verified' : 'Campus email verified',
                icon: t.isStudentVerified ? Icons.verified : Icons.mail_outline,
              ),
              PillTag(
                text: '${t.onTimeRate}% on-time (${t.completedLoans} loans)',
                icon: Icons.timer_outlined,
                bg: scheme.secondaryContainer,
                fg: scheme.onSecondaryContainer,
              ),
              if (t.overdueStrikes > 0)
                PillTag(
                  text: '${t.overdueStrikes} late strike${t.overdueStrikes == 1 ? '' : 's'}',
                  icon: Icons.warning_amber_rounded,
                  bg: scheme.errorContainer,
                  fg: scheme.onErrorContainer,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens a modal sheet allowing either party on a loan to submit a damage or
/// non-return dispute with optional photo evidence.
Future<void> showDisputeSheet(BuildContext context, LoanModel loan) async {
  String reason = 'item_damaged';
  final notes = TextEditingController();
  XFile? photo;
  bool submitting = false;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Report loan issue · ${loan.itemTitle}',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Submit condition evidence so an admin can review handover/return photos and decide the deposit.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in AppStatic.disputeReasons)
                      ChoiceChip(
                        label: Text(AppStatic.pretty(r)),
                        selected: reason == r,
                        onSelected: (_) => setSheet(() => reason = r),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: notes,
                  label: 'What happened?',
                  hint: 'Describe damage, missing parts, or overdue situation',
                  maxLines: 3,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: submitting
                      ? null
                      : () async {
                          final picked = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 1200,
                            imageQuality: 80,
                          );
                          if (picked != null) setSheet(() => photo = picked);
                        },
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(
                    photo == null
                        ? 'Attach evidence photo (optional)'
                        : 'Photo attached: ${photo!.name}',
                  ),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  text: 'Submit dispute report',
                  icon: Icons.report_problem_outlined,
                  isLoading: submitting,
                  onPressed: () async {
                    setSheet(() => submitting = true);
                    final vm = context.read<CommunityViewModel>();
                    final created = await vm.submitDispute(
                      loan.id,
                      reason: reason,
                      description: notes.text,
                      evidencePhotoPath: photo?.path,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) {
                      showSnack(
                        context,
                        created != null
                            ? 'Dispute #${created.id} submitted for admin review.'
                            : (vm.actionError ?? 'Could not submit dispute'),
                        isError: created == null,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Opens a sheet to report a user for safety/rule violations.
Future<void> showReportUserSheet(
  BuildContext context,
  int userId,
  String userName,
) async {
  String reason = AppStatic.reportReasons.first;
  final details = TextEditingController();
  bool submitting = false;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Report $userName',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in AppStatic.reportReasons)
                    ChoiceChip(
                      label: Text(AppStatic.pretty(r)),
                      selected: reason == r,
                      onSelected: (_) => setSheet(() => reason = r),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: details,
                label: 'Details (optional)',
                hint: 'Share what happened',
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                text: 'Send safety report',
                isLoading: submitting,
                onPressed: () async {
                  setSheet(() => submitting = true);
                  final vm = context.read<CommunityViewModel>();
                  final ok = await vm.reportUser(
                    userId,
                    reason,
                    details: details.text,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    showSnack(
                      context,
                      ok
                          ? 'Report submitted to campus admins.'
                          : (vm.actionError ?? 'Could not submit report'),
                      isError: !ok,
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
