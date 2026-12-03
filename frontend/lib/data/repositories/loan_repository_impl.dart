import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../data/models/loan_charges_model.dart';
import '../../data/models/loan_model.dart';
import '../../data/models/paged.dart';
import 'loan_repository.dart';

/// Concrete implementation of [LoanRepository] backed by the Express API.
class LoanRepositoryImpl implements LoanRepository {
  /// API client used to make authenticated HTTP requests.
  final ApiClient _apiClient;

  /// Creates a [LoanRepositoryImpl] with the given [apiClient].
  LoanRepositoryImpl(this._apiClient);

  @override
  Future<LoanModel> createLoan(int requestId) async {
    final json = await _apiClient.post(
      AppConstants.loansEndpoint,
      body: {'request_id': requestId},
    );
    return LoanModel.fromJson(json['loan']);
  }

  @override
  Future<Paged<LoanModel>> getBorrowing({int page = 1, int limit = 50}) async {
    final json = await _apiClient.get(
      AppConstants.borrowingEndpoint,
      query: {'page': page, 'limit': limit},
    );
    return Paged<LoanModel>.fromJson(json, 'loans', LoanModel.fromJson);
  }

  @override
  Future<Paged<LoanModel>> getLending({int page = 1, int limit = 50}) async {
    final json = await _apiClient.get(
      AppConstants.lendingEndpoint,
      query: {'page': page, 'limit': limit},
    );
    return Paged<LoanModel>.fromJson(json, 'loans', LoanModel.fromJson);
  }

  @override
  Future<LoanModel> getLoan(int id) async {
    final json = await _apiClient.get('${AppConstants.loansEndpoint}/$id');
    return LoanModel.fromJson(json['loan']);
  }

  @override
  Future<LoanModel> handover(int id, String code) async {
    final json = await _apiClient.patch(
      '${AppConstants.loansEndpoint}/$id/handover',
      body: {'code': code.trim()},
    );
    return LoanModel.fromJson(json['loan']);
  }

  @override
  Future<LoanModel> returnLoan(int id) async {
    final json = await _apiClient.patch(
      '${AppConstants.loansEndpoint}/$id/return',
    );
    return LoanModel.fromJson(json['loan']);
  }

  @override
  Future<LoanCharges> getCharges(int loanId) async {
    final json = await _apiClient.get(AppConstants.loanChargesEndpoint(loanId));
    return LoanCharges.fromJson(
      Map<String, dynamic>.from(json['charges'] as Map),
    );
  }

  @override
  Future<LoanCharges> quoteRequest(int requestId) async {
    final json = await _apiClient.get(
      AppConstants.requestChargesEndpoint(requestId),
    );
    return LoanCharges.fromJson(
      Map<String, dynamic>.from(json['charges'] as Map),
    );
  }

  /// The deposit / insurance endpoints answer with `{ loan, charges, payment }`,
  /// so the caller gets the fresh loan back instead of re-fetching it.
  ///
  /// `payment_reference` is only sent when a real gateway gave us one; the
  /// backend mints its own reference otherwise.
  @override
  Future<LoanModel> payDeposit(
    int loanId,
    String method, {
    String? reference,
  }) async => LoanModel.fromJson(
    (await _apiClient.post(
      AppConstants.payLoanDepositEndpoint(loanId),
      body: {
        'method': method,
        if (reference case final ref?) 'payment_reference': ref,
      },
    ))['loan'],
  );

  @override
  Future<LoanModel> payInsurance(
    int loanId,
    String method, {
    String? reference,
  }) async => LoanModel.fromJson(
    (await _apiClient.post(
      AppConstants.payLoanInsuranceEndpoint(loanId),
      body: {
        'method': method,
        if (reference case final ref?) 'payment_reference': ref,
      },
    ))['loan'],
  );

  @override
  Future<LoanModel> payRental(
    int loanId,
    String method, {
    String? reference,
  }) async => LoanModel.fromJson(
    (await _apiClient.post(
      AppConstants.payLoanRentalEndpoint(loanId),
      body: {
        'method': method,
        if (reference case final ref?) 'payment_reference': ref,
      },
    ))['loan'],
  );

  @override
  Future<LoanModel> refundDeposit(int loanId, {String? reference}) async =>
      LoanModel.fromJson(
        (await _apiClient.post(
          AppConstants.refundLoanDepositEndpoint(loanId),
          body: {if (reference case final ref?) 'payment_reference': ref},
        ))['loan'],
      );

  @override
  Future<Map<String, dynamic>> initiateEsewa(int loanId, String kind) async {
    final json = await _apiClient.post(
      AppConstants.esewaInitiateEndpoint(loanId),
      body: {'kind': kind},
    );
    return Map<String, dynamic>.from(json['booking'] as Map? ?? json);
  }

  @override
  Future<LoanModel> verifyEsewa(
    int loanId, {
    required String kind,
    required String bookingId,
    String? correlationId,
    String? transactionUuid,
    bool allowTestConfirm = false,
  }) async {
    final json = await _apiClient.post(
      AppConstants.esewaVerifyEndpoint(loanId),
      body: {
        'kind': kind,
        'booking_id': bookingId,
        if (correlationId != null && correlationId.isNotEmpty)
          'correlation_id': correlationId,
        if (transactionUuid != null && transactionUuid.isNotEmpty)
          'transaction_uuid': transactionUuid,
        if (allowTestConfirm) 'allow_test_confirm': true,
      },
    );
    return LoanModel.fromJson(json['loan']);
  }

  @override
  Future<void> cancelEsewa(int loanId, String bookingId) async {
    await _apiClient.post(
      AppConstants.esewaCancelEndpoint(loanId),
      body: {'booking_id': bookingId},
    );
  }
}
