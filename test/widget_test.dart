import 'package:flutter_test/flutter_test.dart';
import 'package:sharetrip_student_driver/main.dart';

void main() {
  testWidgets('Shows backend setup instructions when Supabase is not configured', (tester) async {
    await tester.pumpWidget(const ShareTripApp(backendConfigured: false));
    expect(find.text('Supabase is not configured'), findsOneWidget);
    expect(find.textContaining('SUPABASE_URL'), findsOneWidget);
  });
}
