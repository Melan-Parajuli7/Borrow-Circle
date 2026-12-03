import '../../data/models/admin_stats.dart';
import '../../data/models/admin_user.dart';
import '../../data/models/admin_item.dart';
import '../../data/models/admin_request.dart';
import '../../data/models/admin_loan.dart';
import '../../data/models/admin_review.dart';
import '../../data/models/admin_chat.dart';
import '../../data/models/paged.dart';
import '../../data/repositories/admin_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for the admin dashboard.
///
/// Holds the platform counters plus the newest rows of each collection.
/// Delegates all data operations to the [AdminRepository].
class AdminDashboardViewModel extends BaseViewModel {
  /// Creates an [AdminDashboardViewModel] backed by [repository].
  AdminDashboardViewModel(this._repository);

  /// Repository used to fetch dashboard data.
  final AdminRepository _repository;

  AdminStats? _stats;

  /// The platform counters, or null until the first load finishes.
  AdminStats? get stats => _stats;

  final List<AdminUser> _newUsers = [];
  /// The newest accounts.
  List<AdminUser> get newUsers => _newUsers;

  final List<AdminItem> _newItems = [];
  /// The newest listings.
  List<AdminItem> get newItems => _newItems;

  final List<AdminRequest> _newRequests = [];
  /// The newest borrow requests.
  List<AdminRequest> get newRequests => _newRequests;

  final List<AdminLoan> _newLoans = [];
  /// The newest loans.
  List<AdminLoan> get newLoans => _newLoans;

  final List<AdminReview> _newReviews = [];
  /// The newest reviews.
  List<AdminReview> get newReviews => _newReviews;

  final List<AdminSupportChat> _newSupportChats = [];
  /// The newest support conversations.
  List<AdminSupportChat> get newSupportChats => _newSupportChats;

  /// Loads the dashboard counters and the newest rows of each collection.
  ///
  /// Each section is loaded independently: if one endpoint fails (e.g. reviews
  /// or support chats) the rest still render, so a single bad call never
  /// blanks the whole dashboard.
  Future<void> load() async {
    await runWithLoading(() async {
      Future<T?> safe<T>(Future<T> f) async {
        try {
          return await f;
        } catch (_) {
          return null;
        }
      }

      final results = await Future.wait([
        safe(_repository.getDashboardStats()),
        safe(_repository.getUsers(page: 1, limit: 5)),
        safe(_repository.getItems(page: 1, limit: 5)),
        safe(_repository.getRequests(page: 1, limit: 5)),
        safe(_repository.getLoans(page: 1, limit: 5)),
        safe(_repository.getReviews(page: 1, limit: 5)),
        safe(_repository.getSupportChats(page: 1, limit: 5)),
      ]);
      final stats = results[0] as AdminStats?;
      final users = results[1] as Paged<AdminUser>?;
      final items = results[2] as Paged<AdminItem>?;
      final requests = results[3] as Paged<AdminRequest>?;
      final loans = results[4] as Paged<AdminLoan>?;
      final reviews = results[5] as Paged<AdminReview>?;
      final supportChats = results[6] as Paged<AdminSupportChat>?;
      if (stats != null) _stats = stats;
      if (users != null) _newUsers..clear()..addAll(users.data);
      if (items != null) _newItems..clear()..addAll(items.data);
      if (requests != null) _newRequests..clear()..addAll(requests.data);
      if (loans != null) _newLoans..clear()..addAll(loans.data);
      if (reviews != null) _newReviews..clear()..addAll(reviews.data);
      if (supportChats != null) {
        _newSupportChats..clear()..addAll(supportChats.data);
      }
    });
  }

  @override
  void reset() {
    super.reset();
    _stats = null;
    _newUsers.clear();
    _newItems.clear();
    _newRequests.clear();
    _newLoans.clear();
    _newReviews.clear();
    _newSupportChats.clear();
  }
}
