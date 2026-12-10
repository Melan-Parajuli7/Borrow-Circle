import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/group_model.dart';
import '../../data/models/item_model.dart';
import '../../data/repositories/group_repository.dart';
import 'base_viewmodel.dart';

/// ViewModel for group management.
///
/// Holds the list of campus groups (built from group items), tracks locally
/// joined group memberships per user, and delegates API queries to
/// [GroupRepository].
class GroupViewModel extends BaseViewModel {
  static const _joinedPrefix = 'joined_groups_';

  /// Creates a [GroupViewModel] backed by [repository].
  GroupViewModel(this._repository);

  /// Repository used to perform group operations.
  final GroupRepository _repository;

  final List<GroupModel> _groups = [];
  final Set<String> _joinedNames = {};
  int? _userId;
  int _loadToken = 0;

  /// All campus groups.
  List<GroupModel> get groups => _groups;

  /// Normalized names of groups the user explicitly joined.
  Set<String> get joinedNames => Set.unmodifiable(_joinedNames);

  /// Loads all groups.
  Future<void> load() async {
    await runWithLoading(() async {
      _groups
        ..clear()
        ..addAll(await _repository.getGroups());
    });
  }

  /// Loads locally saved group memberships for [userId].
  Future<void> loadJoined(int userId) async {
    final token = ++_loadToken;
    _userId = userId;
    _joinedNames.clear();
    final prefs = await SharedPreferences.getInstance();
    if (token != _loadToken || _userId != userId) return;
    final raw = prefs.getString('$_joinedPrefix$userId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw);
        if (list is List) {
          _joinedNames.addAll(
            list.whereType<String>().map((e) => e.trim().toLowerCase()),
          );
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Whether the user has joined [groupName] as a member.
  bool isJoined(String groupName) =>
      _joinedNames.contains(groupName.trim().toLowerCase());

  /// Whether [userId] acts as an admin/coordinator of [g].
  bool isAdminOf(GroupModel g, int userId) =>
      g.items.any((i) => i.ownerId == userId);

  /// Whether [userId] is either an admin or joined member of [g].
  bool isMemberOf(GroupModel g, int userId) =>
      isAdminOf(g, userId) || isJoined(g.name);

  /// Joins [groupName] for the current user.
  Future<void> joinGroup(String groupName) async {
    final key = groupName.trim().toLowerCase();
    if (key.isEmpty || _joinedNames.contains(key)) return;
    _joinedNames.add(key);
    notifyListeners();
    await _persistJoined();
  }

  /// Leaves [groupName] for the current user.
  Future<void> leaveGroup(String groupName) async {
    final key = groupName.trim().toLowerCase();
    if (_joinedNames.remove(key)) {
      notifyListeners();
      await _persistJoined();
    }
  }

  Future<void> _persistJoined() async {
    final id = _userId;
    if (id == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_joinedPrefix$id', jsonEncode(_joinedNames.toList()));
  }

  /// Groups where the user listed at least one item (acts as coordinator).
  List<GroupModel> managedBy(int userId) =>
      _groups.where((g) => isAdminOf(g, userId)).toList();

  /// Groups where the user is an admin or a joined member.
  List<GroupModel> memberGroupsFor(int userId) =>
      _groups.where((g) => isMemberOf(g, userId)).toList();

  /// Groups the user has not joined and does not coordinate.
  List<GroupModel> othersFor(int userId) =>
      _groups.where((g) => !isMemberOf(g, userId)).toList();

  /// Finds group items that match the given [title].
  ///
  /// Used on the item details screen to suggest group-owned alternatives for a
  /// peer item. Returns a flattened list of [ItemModel] drawn from matching
  /// groups. Returns an empty list on failure.
  Future<List<ItemModel>> findGroupAlternatives(String title) async {
    try {
      final groups = await _repository.findGroupAlternatives(title);
      return groups.expand((g) => g.items).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  void reset() {
    _loadToken++;
    _userId = null;
    _joinedNames.clear();
    _groups.clear();
    super.reset();
  }
}
