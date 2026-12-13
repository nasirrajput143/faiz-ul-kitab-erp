import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:faiz_ul_kitab/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    final authRepository = AuthRepositoryImpl(
      remoteDataSource: AuthRemoteDataSourceImpl(),
    );

    // Build our app and trigger a frame.
    await tester.pumpWidget(FaizUlKitabApp(authRepository: authRepository));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Verify that login title or app name is displayed.
    expect(find.textContaining('Faiz-ul-Kitab'), findsAtLeast(1));
  });
}
