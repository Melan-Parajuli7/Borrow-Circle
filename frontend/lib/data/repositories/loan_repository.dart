import '../../data/models/loan_charges_model.dart';
import '../../data/models/loan_model.dart';
import '../../data/models/paged.dart';

/// Abstract contract for loan data access.
abstract class LoanRepository {
  /// Creates a loan from an approved request.
  Future<LoanModel> createLoan(int requestId);

  /// Fetches loans where the current user is the borrower.
  Future<Paged<LoanModel>> getBorrowing({int page = 1, int limit = 50});

  /// Fetches loans where the current user is the owner (lender).
  Future<Paged<LoanModel>> getLending({int page = 1, int limit = 50});

  /// Fetches a single loan by ID (includes handover code for borrower).
  Future<LoanModel> getLoan(int id);

  /// Confirms handover with the borrower's code.
  Future<LoanModel> handover(int id, String code);

  /// Confirms return of the borrowed item.
  Future<LoanModel> returnLoan(int id);

  /// Deposit + insurance breakdown of an existing loan.
  Future<LoanCharges> getCharges(int loanId);

  /// Deposit + insurance preview of a borrow request (before a loan exists).
  Future<LoanCharges> quoteRequest(int requestId);

  /// Pays the refundable deposit for a loan.
  ///
  /// [method] is one of `wallet`, `card` or `bank`.
  Future<LoanModel> payDeposit(int loanId, String method, {String? reference});

  /// Pays the insurance premium for a loan.
  ///
  /// [method] is one of `wallet`, `card` or `bank`.
  Future<LoanModel> payInsurance(
    int loanId,
    String method, {
    String? reference,
  });

  /// Pays the per-day rent of a loan (after the deposit is secured).
  ///
  /// [method] is one of `wallet`, `card` or `bank`.
  Future<LoanModel> payRental(
    int loanId,
    String method, {
    String? reference,
  });

  /// Refunds the deposit (owner or admin, once the item is back).
  Future<LoanModel> refundDeposit(int loanId, {String? reference});

  /// Books an eSewa Intent payment for [kind] (`deposit`, `insurance`, or `rental`).
  Future<Map<String, dynamic>> initiateEsewa(int loanId, String kind);

  /// Verifies an eSewa Intent booking and settles the matching loan charge.
  Future<LoanModel> verifyEsewa(
    int loanId, {
    required String kind,
    required String bookingId,
    String? correlationId,
    String? transactionUuid,
    bool allowTestConfirm = false,
  });

  /// Cancels an uncompleted eSewa Intent booking.
  Future<void> cancelEsewa(int loanId, String bookingId);
}
