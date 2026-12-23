import 'package:drag_select_grid_view/src/next/drag_select_controller.dart';
import 'package:drag_select_grid_view/src/next/drag_select_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// In a file of its own because it needs the real binding: `runApp` first
/// builds outside a frame, and `testWidgets` never does.
void main() {
  test("Back clears a selection that's there before `runApp`.", () async {
    final binding = WidgetsFlutterBinding.ensureInitialized();
    final errors = <Object>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) => errors.add(details.exception);
    addTearDown(() => FlutterError.onError = previousOnError);

    final controller = DragSelectController(selectedIndexes: {1});
    late ModalRoute<Object?> route;
    runApp(
      WidgetsApp(
        color: const Color(0xFFFFFFFF),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, __) => builder(context),
        ),
        home: Builder(
          builder: (context) {
            route = ModalRoute.of(context)!;
            return DragSelectView(
              controller: controller,
              child: const SizedBox(),
            );
          },
        ),
      ),
    );
    // Timers build the app and its first frame.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(errors, isEmpty);
    expect(route.willHandlePopInternally, isTrue);

    await binding.handlePopRoute();
    expect(controller.isSelecting, isFalse);
    expect(errors, isEmpty);
  });
}
