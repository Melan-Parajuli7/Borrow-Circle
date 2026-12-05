import '../../core/network/app_exception.dart';
import '../../data/models/loan_charges_model.dart';
import '../../data/models/loan_model.dart';
import '../../data/repositories/loan_repository.dart';
import '../../data/services/offline_cache_service.dart';
import 'base_viewmodel.dart';

/// ViewModel for loan management (borrowing, lending, handover, return).
///
/// Holds the lists of borrowing and lending loans, delegates data
/// operations to the [LoanRepository] and drives the deposit & insurance
/// payment flow.
class LoanViewModel extends BaseViewModel {
  /// Creates a [LoanViewModel] backed by [repository].
  LoanViewModel(this._repository, [this._cache]);

  /// Repository used to perform loan operations.
  final LoanRepository _repository;
  final OfflineCacheService? _cache;

  bool _isOffline = false;

  /// Whether loans are loaded from offline cache.
  bool get isOffline => _isOffline;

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

  /// Loads all loans (borrowing and lending), with offline cache fallback.
  Future<void> load() async {
    setBusy(true);
    clearError();
    try {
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
      _isOffline = false;
      await _cache?.saveJsonList(
        OfflineCacheService.borrowingLoansKey,
        _borrowing.map((e) => e.toJson()).toList(),
      );
      await _cache?.saveJsonList(
        OfflineCacheService.lendingLoansKey,
        _lending.map((e) => e.toJson()).toList(),
      );
      setBusy(false);
    } catch (e) {
      final cachedB = _cache?.readJsonList(OfflineCacheService.borrowingLoansKey) ?? const [];
      final cachedL = _cache?.readJsonList(OfflineCacheService.lendingLoansKey) ?? const [];
      if (cachedB.isNotEmpty || cachedL.isNotEmpty) {
        _borrowing
          ..clear()
          ..addAll(cachedB.map(LoanModel.fromJson));
        _lending
          ..clear()
          ..addAll(cachedL.map(LoanModel.fromJson));
        _isOffline = true;
        setBusy(false);
      } else {
        setError(AppException.friendly(e));
      }
    }
  }

  void _upsertLoan(LoanModel updated) {
    final bIdx = _borrowing.indexWhere((l) => l.id == updated.id);
    if (bIdx != -1) _borrowing[bIdx] = updated;
    final lIdx = _lending.indexWhere((l) => l.id == updated.id);
    if (lIdx != -1) _lending[lIdx] = updated;
  }

  /// Creates a loan from an approved request.
  ///
  /// Returns the created [LoanModel] on success, or `null` on failure.
  Future<LoanModel?> createLoan(int requestId) async {
    return runWithLoadingValue(() async {
      final created = await _repository.createLoan(requestId);
      _lending.removeWhere((l) => l.id == created.id);
      _lending.insert(0, created);
      return created;
    });
  }

  /// Fetches a single loan (includes handover code for borrower).
  ///
  /// Returns the [LoanModel] on success, or `null` on failure.
  Future<LoanModel?> fetchLoan(int id) async {
    _actionError = null;
    notifyListeners();
    try {
      final loan = await _repository.getLoan(id);
      _upsertLoan(loan);
      return loan;
    } on Exception catch (e) {
      _actionError = AppException.friendly(e);
      notifyListeners();
      return null;
    }
  }

  /// Confirms handover with the borrower's code.
  ///
  /// Returns `true` on success, `false` on failure.
  Future<bool> handover(int id, String code) async {
    return runWithLoading(() async {
      final updated = await _repository.handover(id, code);
      _upsertLoan(updated);
    });
  }

  /// Confirms return of the borrowed item.
  ///
  /// Returns the updated [LoanModel] on success, or `null` on failure.
  Future<LoanModel?> returnLoan(int id) async {
    return runWithLoadingValue(() async {
      final updated = await _repository.returnLoan(id);
      _upsertLoan(updated);
      return updated;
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
      _actionError = AppException.friendly(e);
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
      _actionError = AppException.friendly(e);
      notifyListeners();
      return null;
    }
  }

  /// Pays the refundable deposit for [loanId] using [method]
  /// (`wallet`, `card` or `bank`).
  Future<LoanModel?> payDeposit(int loanId, String method) =>
      runWithLoadingValue<LoanModel?>(() async {
        try {
          final updated = await _repository.payDeposit(loanId, method);
          _upsertLoan(updated);
          return updated;
        } on Exception catch (e) {
          _actionError = AppException.friendly(e);
          return null;
        }
      });

  /// Pays the insurance premium for [loanId]. Only allowed once the deposit
  /// is settled, which the API enforces as well.
  Future<LoanModel?> payInsurance(int loanId, String method) =>
      runWithLoadingValue<LoanModel?>(() async {
        try {
          final updated = await _repository.payInsurance(loanId, method);
          _upsertLoan(updated);
          return updated;
        } on Exception catch (e) {
          _actionError = AppException.friendly(e);
          return null;
        }
      });

  /// Pays the per-day rent for [loanId]. Only allowed once the deposit is
  /// settled, which the API enforces as well.
  Future<LoanModel?> payRental(int loanId, String method) =>
      runWithLoadingValue<LoanModel?>(() async {
        try {
          final updated = await _repository.payRental(loanId, method);
          _upsertLoan(updated);
          return updated;
        } on Exception catch (e) {
          _actionError = AppException.friendly(e);
          return null;
        }
      });

  /// Refunds the deposit (owner / admin, after the return is confirmed).
  Future<LoanModel?> refundDeposit(int loanId) =>
      runWithLoadingValue<LoanModel?>(() async {
        try {
          final updated = await _repository.refundDeposit(loanId);
          _upsertLoan(updated);
          return updated;
        } on Exception catch (e) {
          _actionError = AppException.friendly(e);
          return null;
        }
      });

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
