import 'package:flutter/material.dart';

import '../widgets/app_widgets.dart';

/// Displays BorrowCircle's Terms of Service or Privacy Policy.
class LegalDocumentScreen extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<({String heading, String body})> sections;

  const LegalDocumentScreen._({
    required this.title,
    required this.subtitle,
    required this.sections,
  });

  /// Terms of Service screen.
  factory LegalDocumentScreen.terms() => const LegalDocumentScreen._(
    title: 'Terms of Service',
    subtitle: 'BorrowCircle Campus Sharing Guidelines',
    sections: [
      (
        heading: '1. Campus Eligibility',
        body:
            'BorrowCircle is exclusively for verified university students and '
            'recognized campus clubs using an approved academic email address.',
      ),
      (
        heading: '2. Responsible Borrowing & Lending',
        body:
            'Borrowers agree to handle shared equipment with care and return '
            'all accessories on time. Owners and group coordinators agree to '
            'describe item condition accurately and inspect items together at handover.',
      ),
      (
        heading: '3. Handover Verification & Deposits',
        body:
            'Handovers require the 6-digit verification code or QR scan. '
            'Any refundable security deposit is held until the owner confirms '
            'the item has been returned.',
      ),
      (
        heading: '4. Disputes & Community Safety',
        body:
            'Report damaged, lost, or overdue items promptly via Support Chat '
            'so campus administrators can mediate.',
      ),
    ],
  );

  /// Privacy Policy screen.
  factory LegalDocumentScreen.privacy() => const LegalDocumentScreen._(
    title: 'Privacy Policy',
    subtitle: 'How BorrowCircle protects your campus data',
    sections: [
      (
        heading: '1. Information We Collect',
        body:
            'We collect your name, university email, profile photo, item '
            'listings, loan records, reviews, and in-app chat messages needed '
            'to coordinate campus sharing.',
      ),
      (
        heading: '2. How Your Data Is Used',
        body:
            'Your profile name, avatar, and peer reviews are visible to other '
            'verified members on your campus to build trust during borrowing '
            'and lending.',
      ),
      (
        heading: '3. Device Permissions',
        body:
            'Camera and photo library access are requested only when scanning '
            'handover QR codes or attaching photos for listings and returns.',
      ),
      (
        heading: '4. Data Retention & Support',
        body:
            'You can update your profile details anytime or reach out through '
            'Contact Admin for account and data removal requests.',
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(title: title),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 15,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final s in sections) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.heading,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.body,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
