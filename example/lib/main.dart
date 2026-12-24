import 'package:material_ui/material_ui.dart';

import 'example.dart' show SimpleGridPage;
import 'grid_view_page.dart';
import 'limit_page.dart';
import 'options_page.dart';
import 'sections_page.dart';
import 'select_button_page.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.blue),
      home: const HomePage(),
    );
  }
}

/// Lists the examples. Each one is a page of its own, to copy from.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static const _pages = <(String, String, Widget)>[
    (
      'Simple grid',
      'Long-press an item, then drag',
      SimpleGridPage(),
    ),
    (
      'Sections',
      'Drag from one month to the next',
      SectionsPage(),
    ),
    (
      'Limit and locked items',
      'Up to 10 items, and "Select all"',
      LimitPage(),
    ),
    (
      'Select button',
      'Swipe sideways to select, and long presses do something else',
      SelectButtonPage(),
    ),
    (
      'DragSelectGridView',
      'The shortcut for a simple grid',
      GridViewPage(),
    ),
    (
      'All options',
      'Change how it selects, scrolls and looks',
      OptionsPage(),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('drag_select_grid_view')),
      body: ListView(
        children: [
          for (final (title, subtitle, page) in _pages)
            ListTile(
              title: Text(title),
              subtitle: Text(subtitle),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => page),
              ),
            ),
          ListTile(
            title: const Text('All options, as the first page'),
            subtitle: const Text('To try the back button with no page below'),
            onTap: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => const OptionsPage(otherPages: HomePage()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
