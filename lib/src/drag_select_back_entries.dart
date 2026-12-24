import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Makes the back button leave the selection, on every page that shows it.
///
/// While selecting, each page with at least one view of the controller has one
/// entry in its local history, however many views it has. A back press removes
/// the entry instead of leaving the page.
///
/// Internal to the package: it must not be exported.
class DragSelectBackEntries {
  /// Creates the entries of a controller, which has no views yet.
  DragSelectBackEntries({
    required ValueGetter<bool> isSelecting,
    required VoidCallback onBack,
  })  : _isSelecting = isSelecting,
        _onBack = onBack;

  final ValueGetter<bool> _isSelecting;

  /// Leaves the selection, after a back press.
  final VoidCallback _onBack;

  final _views = <Object, _ViewPlace>{};
  final _entries = <ModalRoute<Object?>, LocalHistoryEntry>{};
  var _isUpdateScheduled = false;
  var _isRecheckScheduled = false;

  /// The pages on which a back press is being handled right now.
  ///
  /// It's shared by all controllers, because one that reacts to another's back
  /// press can't change its own entry on that page either.
  static final _pagesHandlingBack = <ModalRoute<Object?>>{};

  /// The pages that have an entry, or may need one.
  @visibleForTesting
  Set<ModalRoute<Object?>> get pages => {
        ..._entries.keys,
        for (final view in _views.values) view.route,
      };

  /// Adds [view], or changes what's known about it.
  ///
  /// A view with no [route] above it has no back press to handle.
  void setView(
    Object view, {
    required ModalRoute<Object?>? route,
    required bool impliesAppBarDismissal,
  }) {
    if (route == null) {
      _views.remove(view);
    } else {
      _views[view] = (
        route: route,
        impliesAppBarDismissal: impliesAppBarDismissal,
      );
    }
    _scheduleUpdate();
  }

  /// Forgets [view], which is going away or has another controller now.
  void removeView(Object view) {
    _views.remove(view);
    _scheduleUpdate();
  }

  /// Makes the entries match the selection, after it changed.
  void update() {
    // The controller also works without views, even before there's a binding.
    if (_views.isEmpty && _entries.isEmpty) return;

    // If an update is already scheduled, widgets may be being built outside a
    // frame, as `runApp` does the first time.
    if (_isUpdateScheduled ||
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks) {
      _scheduleUpdate();
    } else {
      _updatePages();
    }
  }

  /// Updates the entries after the frame.
  ///
  /// Changing an entry rebuilds its page, which can't be done while widgets are
  /// being built or disposed. Waiting also means that a view that moves to
  /// another place in the same frame doesn't lose its entry.
  void _scheduleUpdate() {
    if (_isUpdateScheduled) return;
    _isUpdateScheduled = true;
    _runAfterFrame(() {
      _isUpdateScheduled = false;
      _updatePages();
    });
  }

  void _updatePages() {
    final pages = this.pages;
    pages.where(_canChange).forEach(_updatePage);

    // Only later can a closed page be told apart from one that's handling a
    // back press.
    if (!_isRecheckScheduled && !pages.every(_canChange)) {
      _isRecheckScheduled = true;
      scheduleMicrotask(_recheckPages);
    }
  }

  void _recheckPages() {
    _isRecheckScheduled = false;
    // A closed page takes its entries along.
    _entries.removeWhere((page, _) => !page.isActive);
    pages.where(_canChange).forEach(_updatePage);
  }

  /// Whether the entries of [page] can be changed now.
  ///
  /// They can't once it's closed, or while it handles a back press. Flutter
  /// usually makes the page inactive for that too, whoever added the entry, but
  /// not if the app uses `Navigator.onPopPage`.
  static bool _canChange(ModalRoute<Object?> page) =>
      page.isActive && !_pagesHandlingBack.contains(page);

  void _updatePage(ModalRoute<Object?> page) {
    final views = _views.values.where((view) => view.route == page);
    // Null if the page needs no entry.
    final impliesAppBarDismissal = _isSelecting() && views.isNotEmpty
        ? views.any((view) => view.impliesAppBarDismissal)
        : null;
    if (_entries[page]?.impliesAppBarDismissal == impliesAppBarDismissal) {
      return;
    }

    // An entry can't be changed, only replaced.
    _entries.remove(page)?.remove();
    if (impliesAppBarDismissal != null) {
      final entry = LocalHistoryEntry(
        impliesAppBarDismissal: impliesAppBarDismissal,
        onRemove: () => _handleRemoved(page),
      );
      _entries[page] = entry;
      page.addLocalHistoryEntry(entry);
    }
    _reportBackHandling(page);
  }

  void _handleRemoved(ModalRoute<Object?> page) {
    // [_updatePage] forgets an entry before removing it, so one that's still
    // here was removed by a back press.
    if (_entries.remove(page) == null) return;

    _reportBackHandling(page);
    _pagesHandlingBack.add(page);
    try {
      _onBack();
    } finally {
      _pagesHandlingBack.remove(page);
    }
  }

  /// Makes Flutter tell Android whether the app handles back.
  ///
  /// It doesn't by itself when the local history changes, so on the first page
  /// of an app, Android's predictive back would close the app while selecting.
  /// It does when a [PopEntry] comes or goes, and then it takes everything on
  /// the page into account. That's why this adds one just to remove it.
  static void _reportBackHandling(ModalRoute<Object?> page) {
    // After the frame, because Flutter may be going through the page's
    // [PopEntry]s now, if a [PopScope] of the app changed the selection.
    _runAfterFrame(() {
      final entry = _IdlePopEntry();
      page
        ..registerPopEntry(entry)
        ..unregisterPopEntry(entry);
    });
  }

  static void _runAfterFrame(VoidCallback callback) {
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => callback())
      ..ensureVisualUpdate();
  }
}

/// Where a view is, and what it asks for.
typedef _ViewPlace = ({
  ModalRoute<Object?> route,
  bool impliesAppBarDismissal,
});

/// A [PopEntry] that never keeps the page from closing.
class _IdlePopEntry extends PopEntry<Object?> {
  @override
  final canPopNotifier = const AlwaysStoppedAnimation(true);
}
