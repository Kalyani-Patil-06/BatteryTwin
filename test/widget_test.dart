import 'package:batterytwin/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('BatteryTwin app renders Live Twin Home and 4 tabs', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: BatteryTwinApp()));
    await tester.pump();

    expect(find.text('BatteryTwin'), findsOneWidget);
    expect(find.text('Live Twin'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('Runner'), findsOneWidget);
    expect(find.text('Proof'), findsOneWidget);
  });
}
