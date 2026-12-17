import 'package:f2c/core/widgets/app_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Regression: the customer category/farmer chip rows could not be
  // scrolled with a mouse on desktop web.
  Future<List<String>> pumpRow(WidgetTester tester, {int count = 30, double width = 500}) async {
    final tapped = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: AppHorizontalScroller(
                children: [
                  for (var i = 0; i < count; i++)
                    ActionChip(
                      label: Text('Chip $i'),
                      onPressed: () => tapped.add('Chip $i'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tapped;
  }

  double offset(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

  testWidgets('a mouse drag scrolls the row', (tester) async {
    await pumpRow(tester);
    expect(offset(tester), 0);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppHorizontalScroller)),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(-200, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(offset(tester), greaterThan(0));
  });

  testWidgets('arrows appear only when there is more to scroll, and work', (tester) async {
    await pumpRow(tester);
    expect(find.byIcon(Icons.chevron_left), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(offset(tester), greaterThan(0));
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);

    // Scroll to the very end: the forward arrow goes away.
    final position = tester.state<ScrollableState>(find.byType(Scrollable)).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
  });

  testWidgets('no arrows when everything fits', (tester) async {
    await pumpRow(tester, count: 2, width: 800);
    expect(find.byIcon(Icons.chevron_left), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  testWidgets('chips under the edge fade are still tappable', (tester) async {
    final tapped = await pumpRow(tester, width: 500);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);

    // The right fade is 56px wide; the 32px arrow button hugs the right
    // edge. A point 48px in from the edge is under the fade but not the
    // button, and there is a chip beneath it.
    final rowRect = tester.getRect(find.byType(AppHorizontalScroller));
    await tester.tapAt(Offset(rowRect.right - 48, rowRect.center.dy));
    await tester.pumpAndSettle();

    expect(tapped, hasLength(1), reason: 'the decorative fade must not swallow taps');
  });
}
