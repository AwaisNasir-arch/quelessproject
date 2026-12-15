import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:queueless/main.dart';
import 'package:queueless/services/queue_service.dart';

void main() {
  testWidgets('App loads successfully', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => QueueService(),
        child: const QueueLessApp(),
      ),
    );

    expect(find.byType(QueueLessApp), findsOneWidget);
  });
}
