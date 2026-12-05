import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models/loan_model.dart';
import '../utils/format.dart';
import '../widgets/app_widgets.dart';

/// Metadata describing a generated and saved PDF receipt.
class PdfDownloadResult {
  final String fileName;
  final String displayPath;
  final String uriOrPath;

  const PdfDownloadResult({
    required this.fileName,
    required this.displayPath,
    required this.uriOrPath,
  });
}

/// Builds plain-text receipts and downloadable PDF 1.4 certificates for
/// completed loans and borrowing history.
class ReceiptExportService {
  ReceiptExportService._();

  static const _channel = MethodChannel('com.borrowcircle/downloads');

  /// Returns a human-readable receipt string for [loan].
  static String receiptText(LoanModel loan) {
    final lines = <String>[
      'BORROWCIRCLE DIGITAL RETURN RECEIPT',
      'Loan serial: ${Fmt.loanCode(loan.id)}',
      'Item: ${loan.itemTitle}',
      'Borrower: ${loan.borrowerName}',
      'Owner: ${loan.ownerName}',
      'Loan period: ${loan.startDate} to ${loan.endDate}',
      'Handover: ${loan.handedOverAt?.toLocal().toString() ?? 'Not recorded'}',
      'Returned: ${loan.returnedAt?.toLocal().toString() ?? 'Not recorded'}',
      if (loan.hasCharges) ...[
        'Deposit: ${Fmt.money(loan.depositAmount)} (${loan.depositRefunded ? 'Refunded' : (loan.depositPaid ? 'Held' : 'Unpaid')})',
        if (loan.rentalTotal > 0) 'Rental: ${Fmt.money(loan.rentalTotal)}',
        if (loan.insuranceAmount > 0)
          'Insurance: ${Fmt.money(loan.insuranceAmount)}',
        if (loan.refundReference != null)
          'Refund ref: ${loan.refundReference}',
      ],
      'Status: Verified return',
    ];
    return '${lines.join('\n')}\n';
  }

  /// Copies the receipt text for [loan] to the system clipboard.
  static Future<void> copy(LoanModel loan) async {
    await Clipboard.setData(ClipboardData(text: receiptText(loan)));
  }

  /// Displays a styled in-app Digital Return Certificate dialog matching the
  /// downloadable PDF layout 1:1.
  static Future<void> showCertificateDialog(
    BuildContext context,
    LoanModel loan,
  ) async {
    final scheme = Theme.of(context).colorScheme;
    final serial = Fmt.loanCode(loan.id);
    final handedOver = loan.handedOverAt != null
        ? Fmt.day(loan.handedOverAt!.toLocal().toIso8601String())
        : 'Not recorded';
    final returned = loan.returnedAt != null
        ? Fmt.day(loan.returnedAt!.toLocal().toIso8601String())
        : 'Not recorded';
    final issuedOn = Fmt.day(DateTime.now().toIso8601String());
    final depositStatus = loan.depositForfeited
        ? 'Forfeited'
        : (loan.depositRefunded
              ? 'Refunded'
              : (loan.depositPaid ? 'Held (Refund pending)' : 'Unpaid'));
    final depositColor = loan.depositForfeited
        ? scheme.error
        : (loan.depositRefunded ? const Color(0xFF0F766E) : scheme.onSurfaceVariant);

    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Teal header banner (mirrors the PDF header)
                Container(
                  color: const Color(0xFF0F766E),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BorrowCircle',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Digital Return Certificate & Receipt',
                              style: TextStyle(
                                color: Color(0xFFE6F5F3),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            serial,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              loan.isReturned ? 'VERIFIED RETURN' : 'LOAN RECEIPT',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status banner (mirrors PDF status summary box)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: loan.depositForfeited
                              ? scheme.errorContainer
                              : const Color(0xFFE8F5F3),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: loan.depositForfeited
                                ? scheme.error.withValues(alpha: 0.35)
                                : const Color(0xFFB3D9D1),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loan.isReturned
                                  ? 'Return Completed Successfully'
                                  : 'Active Loan Certificate',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: loan.depositForfeited
                                    ? scheme.onErrorContainer
                                    : const Color(0xFF0F766E),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Serial: $serial · Issued: $issuedOn',
                              style: TextStyle(
                                fontSize: 12,
                                color: loan.depositForfeited
                                    ? scheme.onErrorContainer
                                    : const Color(0xFF33474D),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Section 1: Loan Summary
                      Text(
                        'Loan Summary',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: scheme.onSurface,
                        ),
                      ),
                      const Divider(height: 14),
                      _certRow(
                        context,
                        'Item',
                        loan.itemTitle.isEmpty ? 'Campus item' : loan.itemTitle,
                      ),
                      _certRow(context, 'Borrower', loan.borrowerName),
                      _certRow(context, 'Owner / Lender', loan.ownerName),
                      _certRow(
                        context,
                        'Loan Period',
                        Fmt.range(loan.startDate, loan.endDate),
                      ),
                      _certRow(context, 'Handover Date', handedOver),
                      _certRow(context, 'Returned Date', returned),

                      const SizedBox(height: 14),
                      // Section 2: Deposit & Charges
                      Text(
                        'Deposit & Charges',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: scheme.onSurface,
                        ),
                      ),
                      const Divider(height: 14),
                      if (!loan.hasCharges && loan.lateFee <= 0)
                        Text(
                          'Free campus loan - no deposit, rental, or insurance fees.',
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        )
                      else ...[
                        _certRow(
                          context,
                          'Deposit (Refundable)',
                          '${Fmt.money(loan.depositAmount)} ($depositStatus)',
                          valueColor: depositColor,
                        ),
                        if (loan.rentalTotal > 0)
                          _certRow(
                            context,
                            'Rental (${Fmt.daysText(loan.rentalDays)})',
                            '${Fmt.money(loan.rentalTotal)} (${loan.rentalPaid ? 'Paid' : 'Unpaid'})',
                          ),
                        if (loan.insuranceAmount > 0)
                          _certRow(
                            context,
                            'Insurance',
                            '${Fmt.money(loan.insuranceAmount)} (${loan.insurancePaid ? 'Paid' : 'Unpaid'})',
                          ),
                        if (loan.lateFee > 0)
                          _certRow(
                            context,
                            'Late Fee (${loan.lateDays}d)',
                            Fmt.money(loan.lateFee),
                            valueColor: scheme.error,
                          ),
                        _certRow(
                          context,
                          'Total Charges',
                          Fmt.money(loan.totalCharges + loan.lateFee),
                          boldValue: true,
                        ),
                        if (loan.refundReference != null &&
                            loan.refundReference!.isNotEmpty)
                          _certRow(
                            context,
                            'Refund Reference',
                            loan.refundReference!,
                          ),
                      ],
                      const SizedBox(height: 14),
                      Text(
                        'This BorrowCircle certificate verifies item return and deposit settlement.',
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Clean aligned actions
                      PrimaryButton(
                        text: 'Download PDF',
                        icon: Icons.picture_as_pdf_outlined,
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await downloadReturnPdfWithFeedback(context, loan);
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await copy(loan);
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (context.mounted) {
                                  showSnack(context, 'Receipt copied to clipboard');
                                }
                              },
                              icon: const Icon(Icons.copy_outlined, size: 17),
                              label: const Text('Copy'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Close'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _certRow(
    BuildContext context,
    String label,
    String value, {
    Color? valueColor,
    bool boldValue = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: boldValue ? FontWeight.w800 : FontWeight.w600,
                color: valueColor ?? scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Generates a valid PDF 1.4 digital return certificate for [loan].
  static Uint8List buildReturnPdfBytes(LoanModel loan) {
    final buf = StringBuffer();
    final serial = Fmt.loanCode(loan.id);
    final handedOver = loan.handedOverAt != null
        ? Fmt.day(loan.handedOverAt!.toLocal().toIso8601String())
        : 'Not recorded';
    final returned = loan.returnedAt != null
        ? Fmt.day(loan.returnedAt!.toLocal().toIso8601String())
        : 'Not recorded';
    final generatedOn = Fmt.day(DateTime.now().toIso8601String());

    // Header banner (teal #0F766E)
    buf.writeln('0.059 0.463 0.431 rg');
    buf.writeln('0 742 595 100 re f');

    // Header text
    _text(buf, x: 44, y: 798, size: 22, bold: true, rgb: '1 1 1', text: 'BorrowCircle');
    _text(
      buf,
      x: 44,
      y: 774,
      size: 12,
      rgb: '0.90 0.96 0.95',
      text: 'Digital Return Certificate & Loan Receipt',
    );
    _text(
      buf,
      x: 420,
      y: 798,
      size: 12,
      bold: true,
      rgb: '1 1 1',
      text: serial,
    );
    _text(
      buf,
      x: 420,
      y: 774,
      size: 10,
      rgb: '0.90 0.96 0.95',
      text: 'VERIFIED RETURN',
    );

    // Status summary card
    buf.writeln('0.91 0.96 0.95 rg');
    buf.writeln('44 656 507 62 re f');
    buf.writeln('0.70 0.85 0.82 RG 1 w');
    buf.writeln('44 656 507 62 re S');
    _text(
      buf,
      x: 60,
      y: 695,
      size: 13,
      bold: true,
      rgb: '0.059 0.463 0.431',
      text: 'Return Completed Successfully',
    );
    _text(
      buf,
      x: 60,
      y: 673,
      size: 10,
      rgb: '0.20 0.28 0.30',
      text: 'Serial: $serial   |   Issued: $generatedOn   |   Status: Verified Return',
    );

    // Loan details section
    double y = 620;
    _text(buf, x: 44, y: y, size: 14, bold: true, rgb: '0.06 0.09 0.16', text: 'Loan Summary');
    y -= 10;
    _divider(buf, y);
    y -= 24;

    final rows = <(String, String)>[
      ('Item', loan.itemTitle.isEmpty ? 'Campus item' : loan.itemTitle),
      ('Borrower', loan.borrowerName.isEmpty ? '-' : loan.borrowerName),
      ('Owner / Lender', loan.ownerName.isEmpty ? '-' : loan.ownerName),
      ('Loan Period', Fmt.range(loan.startDate, loan.endDate)),
      ('Handover Date', handedOver),
      ('Returned Date', returned),
    ];

    for (final (label, value) in rows) {
      _text(buf, x: 44, y: y, size: 11, bold: true, rgb: '0.35 0.40 0.48', text: label);
      _text(buf, x: 200, y: y, size: 11, rgb: '0.06 0.09 0.16', text: _truncate(value, 54));
      y -= 10;
      _divider(buf, y, light: true);
      y -= 20;
    }

    // Charges & deposit section
    y -= 10;
    _text(
      buf,
      x: 44,
      y: y,
      size: 14,
      bold: true,
      rgb: '0.06 0.09 0.16',
      text: 'Deposit & Charges',
    );
    y -= 10;
    _divider(buf, y);
    y -= 24;

    if (!loan.hasCharges) {
      _text(
        buf,
        x: 44,
        y: y,
        size: 11,
        rgb: '0.35 0.40 0.48',
        text: 'Free campus loan - no deposit, rental, or insurance fees.',
      );
      y -= 24;
    } else {
      final depositStatus = loan.depositForfeited
          ? 'Forfeited (Late return policy)'
          : (loan.depositRefunded
                ? 'Refunded'
                : (loan.depositPaid ? 'Paid (Refund pending)' : 'Unpaid'));
      final moneyRows = <(String, String)>[
        ('Deposit (Refundable)', '${Fmt.money(loan.depositAmount)} ($depositStatus)'),
        if (loan.rentalTotal > 0)
          (
            'Rental (${loan.rentalDays} days)',
            '${Fmt.money(loan.rentalTotal)} (${loan.rentalPaid ? 'Paid' : 'Unpaid'})',
          ),
        if (loan.insuranceAmount > 0)
          (
            'Insurance',
            '${Fmt.money(loan.insuranceAmount)} (${loan.insurancePaid ? 'Paid' : 'Unpaid'})',
          ),
        if (loan.lateFee > 0)
          (
            'Late Fee (${loan.lateDays}d overdue)',
            Fmt.money(loan.lateFee),
          ),
        ('Total Charges', Fmt.money(loan.totalCharges + loan.lateFee)),
        if (loan.refundReference != null && loan.refundReference!.isNotEmpty)
          ('Refund Reference', loan.refundReference!),
      ];

      for (final (label, value) in moneyRows) {
        _text(buf, x: 44, y: y, size: 11, bold: true, rgb: '0.35 0.40 0.48', text: label);
        _text(buf, x: 200, y: y, size: 11, rgb: '0.06 0.09 0.16', text: _truncate(value, 54));
        y -= 10;
        _divider(buf, y, light: true);
        y -= 20;
      }
    }

    // Footer
    _divider(buf, 88);
    _text(
      buf,
      x: 44,
      y: 66,
      size: 9,
      rgb: '0.45 0.50 0.56',
      text: 'This BorrowCircle digital certificate confirms the item return and deposit settlement.',
    );
    _text(
      buf,
      x: 44,
      y: 52,
      size: 9,
      rgb: '0.45 0.50 0.56',
      text: 'Keep this PDF for your campus borrowing and lending records.',
    );

    return _assemblePdf([buf.toString()]);
  }

  /// Generates a multi-page PDF report for a list of completed loans in history.
  static Uint8List buildHistoryPdfBytes(
    List<LoanModel> loans, {
    String? filterLabel,
    int? myId,
  }) {
    final pages = <String>[];
    var buf = StringBuffer();
    final generatedOn = Fmt.day(DateTime.now().toIso8601String());

    void startPage(bool firstPage) {
      buf = StringBuffer();
      buf.writeln('0.059 0.463 0.431 rg');
      buf.writeln('0 760 595 82 re f');
      _text(buf, x: 44, y: 804, size: 18, bold: true, rgb: '1 1 1', text: 'BorrowCircle - Borrowing History');
      _text(
        buf,
        x: 44,
        y: 780,
        size: 10,
        rgb: '0.90 0.96 0.95',
        text: firstPage
            ? 'Generated: $generatedOn   |   Loans: ${loans.length}${filterLabel != null ? '   |   Filter: $filterLabel' : ''}'
            : 'Borrowing History (continued)',
      );
    }

    startPage(true);
    double y = 730;

    if (loans.isEmpty) {
      _text(
        buf,
        x: 44,
        y: y,
        size: 12,
        rgb: '0.35 0.40 0.48',
        text: 'No completed loans matched the selected filters.',
      );
    } else {
      for (final loan in loans) {
        if (y < 110) {
          _text(buf, x: 44, y: 50, size: 9, rgb: '0.45 0.50 0.56', text: 'BorrowCircle Digital History Report');
          pages.add(buf.toString());
          startPage(false);
          y = 730;
        }
        final serial = Fmt.loanCode(loan.id);
        final role = myId == null
            ? 'Loan'
            : (loan.ownerId == myId ? 'Lent' : 'Borrowed');
        final partner = myId != null && loan.ownerId == myId
            ? loan.borrowerName
            : loan.ownerName;

        _text(
          buf,
          x: 44,
          y: y,
          size: 11,
          bold: true,
          rgb: '0.06 0.09 0.16',
          text: '$serial  -  ${_truncate(loan.itemTitle, 46)}',
        );
        y -= 16;
        _text(
          buf,
          x: 56,
          y: y,
          size: 10,
          rgb: '0.35 0.40 0.48',
          text: _truncate(
            '$role with ${partner.isEmpty ? '-' : partner}  |  ${loan.startDate} to ${loan.endDate}',
            78,
          ),
        );
        y -= 15;
        final settlement = loan.hasCharges
            ? 'Total: ${Fmt.money(loan.totalCharges)} (${loan.depositRefunded ? 'Deposit refunded' : 'Settled'})'
            : 'Free campus loan';
        _text(
          buf,
          x: 56,
          y: y,
          size: 10,
          rgb: '0.059 0.463 0.431',
          text: '$settlement  |  Status: Verified return',
        );
        y -= 10;
        _divider(buf, y, light: true);
        y -= 18;
      }
    }

    _text(
      buf,
      x: 44,
      y: 50,
      size: 9,
      rgb: '0.45 0.50 0.56',
      text: 'BorrowCircle Digital History Report',
    );
    pages.add(buf.toString());
    return _assemblePdf(pages);
  }

  /// Saves the return certificate PDF for [loan] to Downloads (on Android via
  /// MediaStore, or the Downloads/temp folder on other platforms).
  static Future<PdfDownloadResult> downloadReturnPdf(
    LoanModel loan, {
    Directory? targetDir,
  }) async {
    final safeCode = Fmt.loanCode(loan.id);
    final fileName = 'BorrowCircle_Return_$safeCode.pdf';
    final bytes = buildReturnPdfBytes(loan);
    return _saveBytes(fileName, bytes, targetDir: targetDir);
  }

  /// Saves a PDF report for all [loans] in history.
  static Future<PdfDownloadResult> downloadHistoryPdf(
    List<LoanModel> loans, {
    String? filterLabel,
    int? myId,
    Directory? targetDir,
  }) async {
    final stamp = DateTime.now().toIso8601String().split('T').first;
    final fileName = 'BorrowCircle_History_$stamp.pdf';
    final bytes = buildHistoryPdfBytes(
      loans,
      filterLabel: filterLabel,
      myId: myId,
    );
    return _saveBytes(fileName, bytes, targetDir: targetDir);
  }

  /// Attempts to open a previously saved PDF using the system viewer on Android.
  static Future<bool> openPdf(PdfDownloadResult result) async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final ok = await _channel.invokeMethod<bool>('openPdf', {
          'uriOrPath': result.uriOrPath,
        });
        return ok ?? false;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  /// Convenience UI helper to download a return PDF and notify the user.
  static Future<void> downloadReturnPdfWithFeedback(
    BuildContext context,
    LoanModel loan,
  ) async {
    try {
      final result = await downloadReturnPdf(loan);
      if (!context.mounted) return;
      _showSavedSnack(context, result);
    } catch (e) {
      if (!context.mounted) return;
      showSnack(
        context,
        'Could not save PDF: ${e.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    }
  }

  /// Convenience UI helper to download the history PDF and notify the user.
  static Future<void> downloadHistoryPdfWithFeedback(
    BuildContext context,
    List<LoanModel> loans, {
    String? filterLabel,
    int? myId,
  }) async {
    try {
      final result = await downloadHistoryPdf(
        loans,
        filterLabel: filterLabel,
        myId: myId,
      );
      if (!context.mounted) return;
      _showSavedSnack(context, result);
    } catch (e) {
      if (!context.mounted) return;
      showSnack(
        context,
        'Could not save history PDF: ${e.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    }
  }

  static void _showSavedSnack(BuildContext context, PdfDownloadResult result) {
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          backgroundColor: scheme.primary,
          content: Row(
            children: [
              Icon(Icons.picture_as_pdf_outlined, color: scheme.onPrimary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Saved PDF: ${result.displayPath}',
                  style: TextStyle(
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          action: !kIsWeb && Platform.isAndroid
              ? SnackBarAction(
                  label: 'Open',
                  textColor: scheme.onPrimary,
                  onPressed: () => openPdf(result),
                )
              : null,
        ),
      );
  }

  static Future<PdfDownloadResult> _saveBytes(
    String fileName,
    Uint8List bytes, {
    Directory? targetDir,
  }) async {
    if (targetDir == null && !kIsWeb && Platform.isAndroid) {
      try {
        final res = await _channel.invokeMapMethod<String, dynamic>('savePdf', {
          'fileName': fileName,
          'bytes': bytes,
        });
        if (res != null) {
          return PdfDownloadResult(
            fileName: fileName,
            displayPath:
                res['displayPath'] as String? ?? 'Downloads/BorrowCircle/$fileName',
            uriOrPath: res['uriOrPath'] as String? ?? fileName,
          );
        }
      } on MissingPluginException {
        // Fall through to filesystem fallback (e.g. unit tests).
      }
    }

    final dir = targetDir ?? _resolveFallbackDownloadsDir();
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return PdfDownloadResult(
      fileName: fileName,
      displayPath: file.path,
      uriOrPath: file.path,
    );
  }

  static Directory _resolveFallbackDownloadsDir() {
    final home =
        Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      final dl = Directory('$home${Platform.pathSeparator}Downloads');
      if (dl.existsSync()) return dl;
    }
    return Directory.systemTemp;
  }

  // ---- Pure Dart PDF 1.4 builder ----

  static void _text(
    StringBuffer buf, {
    required double x,
    required double y,
    required double size,
    required String rgb,
    required String text,
    bool bold = false,
  }) {
    final font = bold ? '/F2' : '/F1';
    buf.writeln('BT');
    buf.writeln('$rgb rg');
    buf.writeln('$font ${size.toStringAsFixed(1)} Tf');
    buf.writeln('${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} Td');
    buf.writeln('(${_escapePdf(text)}) Tj');
    buf.writeln('ET');
  }

  static void _divider(StringBuffer buf, double y, {bool light = false}) {
    buf.writeln(light ? '0.88 0.90 0.92 RG 0.6 w' : '0.72 0.76 0.80 RG 1 w');
    buf.writeln('44 ${y.toStringAsFixed(1)} m 551 ${y.toStringAsFixed(1)} l S');
  }

  static String _truncate(String s, int max) {
    final clean = s.trim();
    if (clean.length <= max) return clean;
    return '${clean.substring(0, max - 3)}...';
  }

  static String _escapePdf(String input) {
    final normalized = input
        .replaceAll('\u00b7', '-')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201c', '"')
        .replaceAll('\u201d', '"');
    final out = StringBuffer();
    for (final code in normalized.codeUnits) {
      if (code == 0x5C) {
        out.write(r'\\');
      } else if (code == 0x28) {
        out.write(r'\(');
      } else if (code == 0x29) {
        out.write(r'\)');
      } else if (code >= 0x20 && code <= 0x7E) {
        out.writeCharCode(code);
      } else {
        out.write(' ');
      }
    }
    return out.toString();
  }

  static Uint8List _assemblePdf(List<String> pageContents) {
    final out = BytesBuilder(copy: false);
    final offsets = <int>[0]; // 1-based object IDs; index 0 is free head.

    void writeAscii(String s) => out.add(latin1.encode(s));

    void addObject(int id, List<int> bodyBytes) {
      offsets.add(out.length);
      writeAscii('$id 0 obj\n');
      out.add(bodyBytes);
      writeAscii('\nendobj\n');
    }

    // PDF header + binary marker comment
    out.add(const [0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34, 0x0A]);
    out.add(const [0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

    final pageCount = pageContents.length;
    final pageIds = <int>[];
    for (var i = 0; i < pageCount; i++) {
      pageIds.add(5 + i * 2);
    }

    // 1: Catalog
    addObject(1, latin1.encode('<< /Type /Catalog /Pages 2 0 R >>'));
    // 2: Pages
    final kids = pageIds.map((id) => '$id 0 R').join(' ');
    addObject(
      2,
      latin1.encode('<< /Type /Pages /Kids [$kids] /Count $pageCount >>'),
    );
    // 3 & 4: Standard Type1 Fonts
    addObject(
      3,
      latin1.encode(
        '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
      ),
    );
    addObject(
      4,
      latin1.encode(
        '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
      ),
    );

    // 5..N: Page + Content stream pairs
    for (var i = 0; i < pageCount; i++) {
      final pageId = 5 + i * 2;
      final contentId = pageId + 1;
      final streamBytes = latin1.encode(pageContents[i]);

      addObject(
        pageId,
        latin1.encode(
          '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> '
          '/Contents $contentId 0 R >>',
        ),
      );

      final streamHeader = latin1.encode(
        '<< /Length ${streamBytes.length} >>\nstream\n',
      );
      final streamFooter = latin1.encode('\nendstream');
      final combined = BytesBuilder(copy: false)
        ..add(streamHeader)
        ..add(streamBytes)
        ..add(streamFooter);
      addObject(contentId, combined.toBytes());
    }

    // Cross-reference table
    final xrefOffset = out.length;
    final totalObjs = offsets.length;
    writeAscii('xref\n0 $totalObjs\n');
    writeAscii('0000000000 65535 f \n');
    for (var i = 1; i < totalObjs; i++) {
      final off = offsets[i].toString().padLeft(10, '0');
      writeAscii('$off 00000 n \n');
    }
    writeAscii(
      'trailer\n<< /Size $totalObjs /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF\n',
    );

    return out.toBytes();
  }
}
