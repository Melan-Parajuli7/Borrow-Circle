import '../../data/models/loan_charges_model.dart';
import '../../data/models/loan_model.dart';
import '../../data/repositories/loan_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for loan management (borrowing, lending, handover, return).
///
/// Holds the lists of borrowing and lending loans, delegates data
/// operations to the [LoanRepository] and drives the deposit & insurance
/// payment flow.
class LoanViewModel extends BaseViewModel {
  /// Creates a [LoanViewModel] backed by [repository].
  LoanViewModel(this._repository);

  /// Repository used to perform loan operations.
  final LoanRepository _repository;

  final List<LoanModel> _borrowing = [];

  /// Loans where the current user is the borrower.
  List<LoanModel> get borrowing => _borrowing;

  final List<LoanModel> _lending = [];

  /// Loans where the current user is the owner (lender).
  List<LoanModel> get lending => _lending;

  String? _actionError;

  /// Error from the last loan action, if any.
  String? get actionError => _actionError;

  /// Loans that are not yet returned (borrowing).
  List<LoanModel> get activeBorrowing =>
      _borrowing.where((l) => !l.isReturned).toList();

  /// Loans that are not yet returned (lending).
  List<LoanModel> get activeLending =>
      _lending.where((l) => !l.isReturned).toList();

  /// Completed borrowing loans.
  List<LoanModel> get completedBorrowing =>
      _borrowing.where((l) => l.isReturned).toList();

  /// Completed lending loans.
  List<LoanModel> get completedLending =>
      _lending.where((l) => l.isReturned).toList();

  /// Total number of completed loans.
  int get completedCount => completedBorrowing.length + completedLending.length;

  /// Loads all loans (borrowing and lending).
  Future<void> load() async {
    await runWithLoading(() async {
      final results = await Future.wait([
        _repository.getBorrowing(),
        _repository.getLending(),
      ]);
      _borrowing
        ..clear()
        ..addAll(results[0].data);
      _lending
        ..clear()
        ..addAll(results[1].data);
    });
  }

  /// Creates a loan from an approved request.
  ///
  /// Returns the created [LoanModel] on success, or `null` on failure.
  Future<LoanModel?> createLoan(int requestId) async {
    return runWithLoadingValue(() async {
      return await _repository.createLoan(requestId);
    });
  }

  /// Fetches a single loan (includes handover code for borrower).
  ///
  /// Returns the [LoanModel] on success, or `null` on failure.
  Future<LoanModel?> fetchLoan(int id) async {
    _actionError = null;
    notifyListeners();
    try {
      return await _repository.getLoan(id);
    } on Exception catch (e) {
      _actionError = e.toString();
      notifyListeners();
      return null;
    }
  }

  /// Confirms handover with the borrower's code.
  ///
  /// Returns `true` on success, `false` on failure.
  Future<bool> handover(int id, String code) async {
    return runWithLoading(() async {
      await _repository.handover(id, code);
    });
  }

  /// Confirms return of the borrowed item.
  ///
  /// Returns the updated [LoanModel] on success, or `null` on failure.
  Future<LoanModel?> returnLoan(int id) async {
    return runWithLoadingValue(() async {
      return await _repository.returnLoan(id);
    });
  }

  // ---- deposit & insurance ----

  /// Deposit + insurance breakdown of an existing loan.
  Future<LoanCharges?> fetchCharges(int loanId) async {
    _actionError = null;
    notifyListeners();
    try {
      return await _repository.getCharges(loanId);
    } on Exception catch (e) {
      _actionError = e.toString();
      notifyListeners();
      return null;
    }
  }

  /// Deposit + insurance preview for a borrow request.
  Future<LoanCharges?> fetchRequestCharges(int requestId) async {
    _actionError = null;
    notifyListeners();
    try {
      return await _repository.quoteRequest(requestId);
    } on Exception catch (e) {
      _actionError = e.toString();
      notifyListeners();
      return null;
    }
  }

  /// Pays the refundable deposit for [loanId] using [method]
  /// (`wallet`, `card` or `bank`).
  Future<LoanModel?> payDeposit(int loanId, String method) =>
      runWithLoadingValue<LoanModel?>(() async {
        try {
          return await _repository.payDeposit(loanId, method);
        } on Exception catch (e) {
          _actionError = e.toString();
          return null;
        }
      });

  /// Pays the insurance premium for [loanId]. Only allowed once the deposit
  /// is settled, which the API enforces as well.
  Future<LoanModel?> payInsurance(int loanId, String method) =>
      runWithLoadingValue<LoanModel?>(() async {
        try {
          return await _repository.payInsurance(loanId, method);
        } on Exception catch (e) {
          _actionError = e.toString();
          return null;
        }
      });

  /// Pays the per-day rent for [loanId]. Only allowed once the deposit is
  /// settled, which the API enforces as well.
  Future<LoanModel?> payRental(int loanId, String method) =>
      runWithLoadingValue<LoanModel?>(() async {
        try {
          return await _repository.payRental(loanId, method);
        } on Exception catch (e) {
          _actionError = e.toString();
          return null;
        }
      });

  /// Refunds the deposit (owner / admin, after the return is confirmed).
  Future<LoanModel?> refundDeposit(int loanId) =>
      runWithLoadingValue<LoanModel?>(() async {
        try {
          return await _repository.refundDeposit(loanId);
        } on Exception catch (e) {
          _actionError = e.toString();
          return null;
        }
      });

  /// Books an eSewa Intent transaction for [kind] (`deposit`, `insurance`, or `rental`).
  Future<Map<String, dynamic>?> initiateEsewa(int loanId, String kind) =>
      runWithLoadingValue<Map<String, dynamic>?>(() async {
        try {
          _actionError = null;
          return await _repository.initiateEsewa(loanId, kind);
        } on Exception catch (e) {
          _actionError = e.toString();
          return null;
        }
      });

  /// Verifies an eSewa Intent booking and returns the updated [LoanModel].
  Future<LoanModel?> verifyEsewa(
    int loanId, {
    required String kind,
    required String bookingId,
    String? correlationId,
    String? transactionUuid,
    bool allowTestConfirm = false,
  }) => runWithLoadingValue<LoanModel?>(() async {
    try {
      _actionError = null;
      return await _repository.verifyEsewa(
        loanId,
        kind: kind,
        bookingId: bookingId,
        correlationId: correlationId,
        transactionUuid: transactionUuid,
        allowTestConfirm: allowTestConfirm,
      );
    } on Exception catch (e) {
      _actionError = e.toString();
      return null;
    }
  });

  /// Cancels an uncompleted eSewa Intent booking.
  Future<void> cancelEsewa(int loanId, String bookingId) async {
    try {
      await _repository.cancelEsewa(loanId, bookingId);
    } on Exception catch (_) {
      // Best-effort cancellation on dismiss.
    }
  }

  /// Clears the last action error (e.g. when a screen opens a new attempt).
  void clearActionError() {
    _actionError = null;
    notifyListeners();
  }

  @override
  void reset() {
    super.reset();
    _borrowing.clear();
    _lending.clear();
    _actionError = null;
  }
}
