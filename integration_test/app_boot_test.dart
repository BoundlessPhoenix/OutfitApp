import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:outfit_app/app/app.dart';
import 'package:outfit_app/features/home/home_screen.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app boots to the placeholder home screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: OutfitApp()));
    await tester.pumpAndSettle();

    expect(find.byType(CupertinoApp), findsOneWidget);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('OutfitApp'), findsOneWidget);
    expect(find.text('Nothing here yet.'), findsOneWidget);
  });
}
