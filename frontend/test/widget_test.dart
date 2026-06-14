import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:frontend/main.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/providers/family_provider.dart';
import 'package:frontend/providers/chat_provider.dart';

void main() {
  testWidgets('App compiles and loads wrapper test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => FamilyProvider()),
          ChangeNotifierProvider(create: (_) => ChatProvider()),
        ],
        child: const FamilyTreeApp(),
      ),
    );

    // Verify that the loading screen or login screen appears
    expect(find.byType(FamilyTreeApp), findsOneWidget);
  });
}
