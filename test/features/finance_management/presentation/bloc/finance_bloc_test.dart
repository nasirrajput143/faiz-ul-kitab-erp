import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/repositories/finance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_bloc.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_event.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_state.dart';

void main() {
  late FinanceBloc financeBloc;
  late FinanceRepositoryImpl repository;

  setUp(() {
    repository = FinanceRepositoryImpl(
      localDataSource: FinanceLocalDataSourceImpl(),
    );
    financeBloc = FinanceBloc(repository: repository);
  });

  tearDown(() {
    financeBloc.close();
  });

  test('initial state should be FinanceInitial', () {
    expect(financeBloc.state, equals(FinanceInitial()));
  });

  test('should emit [FinanceLoading, FinanceOverviewLoaded] when LoadFinanceOverview is added', () async {
    final expectedStates = [
      FinanceLoading(),
      isA<FinanceOverviewLoaded>().having(
        (state) => state.vouchers.length,
        'vouchers count',
        equals(3),
      ),
    ];

    expectLater(financeBloc.stream, emitsInOrder(expectedStates));

    financeBloc.add(LoadFinanceOverview());
  });

  test('should submit fee payment and emit FeePaymentSuccess', () async {
    final expectedStates = [
      FinanceLoading(),
      isA<FeePaymentSuccess>(),
    ];

    expectLater(financeBloc.stream, emitsInOrder(expectedStates));

    financeBloc.add(const SubmitFeePaymentEvent(voucherId: 'v_103', amountPaid: 6000.0));
  });
}
