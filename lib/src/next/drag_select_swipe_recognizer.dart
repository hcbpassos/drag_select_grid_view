import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Recognizes a swipe along the axis that the touched item allows.
///
/// [GestureDetector] can't do what the view needs:
///
/// * The axis depends on the item under the finger, and a finger that isn't on
///   an item is left to whatever is around the view.
/// * Only one finger counts. Another one neither moves nor ends the swipe.
/// * Screen readers don't get a scroll action, which would select in the middle
///   of the view.
///
/// Like the drags of Flutter, it gives way to what's inside it, such as a list
/// that scrolls the same way, and wins over what's around it.
///
/// Internal to the package: it must not be exported.
class DragSelectSwipeRecognizer extends OneSequenceGestureRecognizer {
  /// Creates a recognizer of swipes.
  DragSelectSwipeRecognizer({
    super.debugOwner,
    required this.findAxis,
    required this.onStart,
    required this.onMove,
    required this.onEnd,
  }) : super(allowedButtonsFilter: (buttons) => buttons == kPrimaryButton);

  /// The axis of the swipe that may start at a global position, or null if none
  /// may.
  ///
  /// Called when a finger comes down, and again right before the swipe starts,
  /// as things may have changed since.
  final Axis? Function(Offset globalPosition) findAxis;

  /// Called when the swipe starts, with the global position where the finger
  /// came down. A call to [onMove] with where it is now comes next.
  final ValueChanged<Offset> onStart;

  /// Called with the global position of the finger each time it moves.
  final ValueChanged<Offset> onMove;

  /// Called when the finger is lifted, or the gesture is canceled, after
  /// [onStart].
  final VoidCallback onEnd;

  /// How the finger that's followed came down, or null if there's none.
  PointerDownEvent? _down;
  Axis? _axis;
  var _hasStarted = false;

  @override
  String get debugDescription => 'swipe to select';

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_down != null) return;
    final axis = findAxis(event.position);
    if (axis == null) return;
    _down = event;
    _axis = axis;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      if (!_hasStarted && _isSwipe(event)) _start();
      if (_hasStarted) {
        invokeCallback<void>('onMove', () => onMove(event.position));
      }
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  /// Whether the finger moved enough along the axis, and mostly along it.
  bool _isSwipe(PointerMoveEvent event) {
    final Offset(:dx, :dy) = event.localPosition - _down!.localPosition;
    final (along, across) = switch (_axis!) {
      Axis.horizontal => (Offset(dx, 0), dy),
      Axis.vertical => (Offset(0, dy), dx),
    };
    if (along.distance < across.abs()) return false;

    // Measured on the screen, as the drags of Flutter do, so that the innermost
    // one wins even if the view is scaled.
    final transform = event.transform;
    final distance = PointerEvent.transformDeltaViaPositions(
      untransformedEndPosition: event.localPosition,
      untransformedDelta: along,
      transform: transform == null ? null : Matrix4.tryInvert(transform),
    ).distance;
    // The same for a mouse. The drags of Flutter start after a single pixel of
    // it, which would turn many clicks into swipes.
    return distance > (gestureSettings?.touchSlop ?? kTouchSlop);
  }

  void _start() {
    final down = _down!;
    if (findAxis(down.position) != _axis) {
      stopTrackingPointer(down.pointer);
      return;
    }
    // First, so that the other gestures are canceled before this one starts.
    resolve(GestureDisposition.accepted);
    _hasStarted = true;
    invokeCallback<void>('onStart', () => onStart(down.position));
  }

  /// Another gesture won.
  @override
  void rejectGesture(int pointer) => stopTrackingPointer(pointer);

  @override
  void didStopTrackingLastPointer(int pointer) {
    resolve(GestureDisposition.rejected);
    final hadStarted = _hasStarted;
    _down = null;
    _axis = null;
    _hasStarted = false;
    if (hadStarted) invokeCallback<void>('onEnd', onEnd);
  }
}
