import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'enquiries_logic.dart';
import 'enquiries_models.dart';
import 'enquiries_repository.dart';
import 'sample_enquiries.dart';

// Shared by the list, the detail page and the nav badge so an edit shows up
// everywhere without refetching.
class EnquiriesController extends ChangeNotifier {
  EnquiriesController({EnquiriesRepository? repository}) : repo = repository ?? EnquiriesRepository();

  final EnquiriesRepository repo;

  EnquiryList? _list;
  DateTime? _fetchedAt;
  bool _loading = false;
  bool _loadingOlder = false;
  String? _error;
  EnquiryFilter _filter = EnquiryFilter.none;
  bool _sampleMode = false;
  EnquiriesSnapshot? _realBeforeSamples;

  EnquiryList? get list => _list;
  DateTime? get fetchedAt => _fetchedAt;
  bool get loading => _loading;
  bool get loadingOlder => _loadingOlder;
  String? get error => _error;
  EnquiryFilter get filter => _filter;
  int get unread => _list?.unread ?? 0;

  // debug only, never sent to the worker
  bool get sampleMode => _sampleMode;

  bool get canLoadOlder => !_sampleMode && (_list?.hasMore ?? false);

  List<Enquiry> get visible => applyFilter(_list?.enquiries ?? const [], _filter);

  Enquiry? byId(String id) {
    for (final e in _list?.enquiries ?? const <Enquiry>[]) {
      if (e.id == id) return e;
    }
    return null;
  }

  EnquiryStatus status(String id) => (_list ?? EnquiryList.empty).status(id);
  List<EnquiryStatus> get statuses => (_list ?? EnquiryList.empty).statuses;

  Future<void> start() async {
    _filter = await repo.savedFilter();
    final cached = await repo.cached();
    if (cached != null && _list == null) {
      _list = cached.list;
      _fetchedAt = cached.fetchedAt;
    }
    notifyListeners();
    await refresh();
  }

  Future<void> refresh() async {
    if (_loading || _sampleMode) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final snap = await repo.fetchFirstPage();
      if (_sampleMode) return; // samples got turned on mid-load
      _list = snap.list;
      _fetchedAt = snap.fetchedAt;
    } on EnquiriesException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Something went wrong while loading your hiring requests.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadOlder() async {
    final current = _list;
    if (current == null || _loadingOlder || !canLoadOlder || current.enquiries.isEmpty) return;
    _loadingOlder = true;
    _error = null;
    notifyListeners();
    try {
      final older = await repo.list(before: current.enquiries.last.createdAt);
      // nothing new came back -> no more pages
      var next = (_list ?? current).appendOlder(older);
      if (older.enquiries.isEmpty) next = next.copyWith(total: next.enquiries.length);
      _list = next;
      _persist();
    } on EnquiriesException catch (e) {
      _error = e.message;
    } finally {
      _loadingOlder = false;
      notifyListeners();
    }
  }

  void setFilter(EnquiryFilter f) {
    final saveNeeded = jsonEncode(f.toJson()) != jsonEncode(_filter.toJson());
    _filter = f;
    notifyListeners();
    if (saveNeeded) repo.saveFilter(f);
  }

  // null if it was deleted. Used when opening from a notification.
  Future<Enquiry?> ensure(String id) async {
    final have = byId(id);
    if (have != null || _sampleMode) return have;
    try {
      final e = await repo.get(id);
      _list = (_list ?? EnquiryList.empty).add(e);
      notifyListeners();
      _persist();
      return e;
    } on EnquiriesException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> markRead(String id) async {
    final e = byId(id);
    if (e == null || !e.unread) return;
    _apply(e.copyWith(readAt: DateTime.now()));
    if (_sampleMode) return;
    try {
      await repo.markRead(id);
    } catch (_) {
      // not a big deal, it gets marked read next time
    }
  }

  // Optimistic: reverts if the save fails and returns the error text.
  Future<String?> update(String id, {String? status, String? note, bool? starred}) async {
    final before = byId(id);
    if (before == null) return 'This request isn’t loaded any more. Refresh and try again.';
    final now = DateTime.now();
    _apply(before.copyWith(
      status: status,
      note: note,
      starred: starred,
      readAt: before.readAt ?? now,
      updatedAt: now,
    ));
    if (_sampleMode) return null;

    try {
      final saved = await repo.update(id, status: status, note: note, starred: starred);
      final current = byId(id);
      if (current != null) {
        // only apply our own fields so a newer edit doesn't get clobbered
        _apply(current.copyWith(
          status: status == null ? null : saved.status,
          statusLabel: status == null ? null : saved.statusLabel,
          note: note == null ? null : saved.note,
          starred: starred == null ? null : saved.starred,
          readAt: current.readAt ?? saved.readAt,
          updatedAt: saved.updatedAt ?? current.updatedAt,
        ));
      }
      return null;
    } catch (e) {
      final current = byId(id);
      if (current != null) {
        _apply(current.copyWith(
          status: status == null ? null : before.status,
          statusLabel: status == null ? null : before.statusLabel,
          note: note == null ? null : before.note,
          starred: starred == null ? null : before.starred,
          updatedAt: before.updatedAt,
        ));
      }
      return e is EnquiriesException ? e.message : 'Couldn’t save that change. Try again.';
    }
  }

  Future<String?> setStatus(String id, String status) => update(id, status: status);
  Future<String?> toggleStar(String id) async {
    final e = byId(id);
    return e == null ? null : update(id, starred: !e.starred);
  }

  Future<void> delete(String id) async {
    final before = _list;
    if (before == null) return;
    _list = before.remove(id);
    notifyListeners();
    if (_sampleMode) return;
    try {
      await repo.delete(id);
      _persist();
    } catch (e) {
      _list = before;
      notifyListeners();
      if (e is EnquiriesException) rethrow;
      throw const EnquiriesException('Couldn’t delete it. Try again.');
    }
  }

  void _apply(Enquiry e) {
    _list = (_list ?? EnquiryList.empty).replace(e);
    notifyListeners();
    _persist();
  }

  void _persist() {
    final list = _list;
    if (_sampleMode || list == null) return;
    repo.saveCache(EnquiriesSnapshot(list, _fetchedAt ?? DateTime.now()));
  }

  /* ── Debug-only sample data ──────────────────────────── */

  void loadSamples() {
    if (!kDebugMode) return;
    if (!_sampleMode && _list != null) {
      _realBeforeSamples = EnquiriesSnapshot(_list!, _fetchedAt ?? DateTime.now());
    }
    _sampleMode = true;
    _error = null;
    _list = EnquiryList.fromItems(sampleEnquiries(DateTime.now()));
    _fetchedAt = DateTime.now();
    notifyListeners();
  }

  Future<void> leaveSamples() async {
    if (!_sampleMode) return;
    _sampleMode = false;
    _list = _realBeforeSamples?.list;
    _fetchedAt = _realBeforeSamples?.fetchedAt;
    _realBeforeSamples = null;
    notifyListeners();
    await refresh();
  }
}
