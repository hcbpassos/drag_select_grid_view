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
  final _entries = <ModalRoute<Object?>, _PageBackEntry>{};
  var _isUpdateScheduled = false;
  var _isRecheckScheduled = false;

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
    update();
  }

  /// Forgets [view], which is going away or has another controller now.
  void removeView(Object view) {
    _views.remove(view);
    update();
  }

  /// Adds and removes entries so that they match the views and the selection.
  void update() {
    // The controller also works without views, even before there's a binding.
    if (_views.isEmpty && _entries.isEmpty) return;

    // Changing an entry rebuilds its page, which can't be done while widgets
    // are being built or disposed. Waiting also means that a view that moves
    // to another place in the same frame doesn't lose its entry.
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      _updatePages();
    } else if (!_isUpdateScheduled) {
      _isUpdateScheduled = true;
      scheduler.addPostFrameCallback((_) {
        _isUpdateScheduled = false;
        _updatePages();
      });
    }
  }

  void _updatePages() {
    final routes = _routes;
    routes.where((route) => route.isActive).forEach(_updatePage);

    // A page isn't active once it's closed, but also while Flutter handles a
    // back press on it, when its entries can't be changed. Only later can the
    // two be told apart.
    if (!_isRecheckScheduled && routes.any((route) => !route.isActive)) {
      _isRecheckScheduled = true;
      scheduleMicrotask(_recheckPages);
    }
  }

  void _recheckPages() {
    _isRecheckScheduled = false;
    // A closed page takes its entries along.
    _entries.removeWhere((route, _) => !route.isActive);
    _routes.where((route) => route.isActive).forEach(_updatePage);
  }

  /// The pages that have an entry, or may need one.
  Set<ModalRoute<Object?>> get _routes => {
        ..._entries.keys,
        for (final view in _views.values) view.route,
      };

  void _updatePage(ModalRoute<Object?> route) {
    final views = _views.values.where((view) => view.route == route);
    final entry = _entries[route];

    if (!_isSelecting() || views.isEmpty) {
      _entries.remove(route);
      entry?.remove();
      return;
    }

    final impliesAppBarDismissal =
        views.any((view) => view.impliesAppBarDismissal);
    if (entry?.impliesAppBarDismissal == impliesAppBarDismissal) return;

    _entries[route] = _PageBackEntry(
      route,
      impliesAppBarDismissal: impliesAppBarDismissal,
      onBack: () {
        _entries.remove(route);
        _onBack();
      },
    )..add();
    // Only now, so that the page always has an entry while selecting.
    entry?.remove();
  }
}

/// Where a view is, and what it asks for.
typedef _ViewPlace = ({
  ModalRoute<Object?> route,
  bool impliesAppBarDismissal,
});

/// The entry of one page.
///
/// It's a [LocalHistoryEntry], which is what handles the back press, and also a
/// [PopEntry] that never blocks anything. Flutter doesn't tell Android about
/// changes in the local history, so on the first page of an app, Android's
/// predictive back would close the app. It does when a [PopEntry] comes or
/// goes, and then it takes the local history into account.
class _PageBackEntry extends PopEntry<Object?> {
  _PageBackEntry(
    this._route, {
    required this.impliesAppBarDismissal,
    required VoidCallback onBack,
  }) : _onBack = onBack;

  final ModalRoute<Object?> _route;
  final bool impliesAppBarDismissal;
  final VoidCallback _onBack;

  late final _historyEntry = LocalHistoryEntry(
    impliesAppBarDismissal: impliesAppBarDismissal,
    onRemove: _handleRemoved,
  );

  /// Whether [remove] is what removes the entry, and not a back press.
  var _isRemoving = false;

  @override
  final canPopNotifier = const AlwaysStoppedAnimation(true);

  void add() {
    _route.addLocalHistoryEntry(_historyEntry);
    _route.registerPopEntry(this);
  }

  /// Removes the entry without a back press.
  void remove() {
    _isRemoving = true;
    _historyEntry.remove();
  }

  void _handleRemoved() {
    if (_isRemoving) {
      _route.unregisterPopEntry(this);
      return;
    }
    // Flutter wouldn't tell Android now, while it handles the back press.
    scheduleMicrotask(() => _route.unregisterPopEntry(this));
    _onBack();
  }
}
