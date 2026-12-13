import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_local_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/repositories/finance_repository_impl.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_bloc.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_event.dart';
import 'package:faiz_ul_kitab/features/finance_management/presentation/bloc/finance_state.dart';

void main() {
  late FinanceBloc financeBloc;
  late FinanceRepositoryImpl repository;

  FeeVoucherModel voucher(String id, String rollNumber, double total,
          double paid, FeeStatus status) =>
      FeeVoucherModel(
        id: id,
        studentId: 'student_$id',
        studentName: 'Test Student $id',
        rollNumber: rollNumber,
        month: 'August 2026',
        totalAmount: total,
        paidAmount: paid,
        status: status,
        dueDate: DateTime(2026, 8, 10),
      );

  setUp(() {
    // The local store starts empty (no demo data); seed it explicitly.
    repository = FinanceRepositoryImpl(
      localDataSource: FinanceLocalDataSourceImpl(
        initialVouchers: [
          voucher('v_101', 'FK-101', 5000, 5000, FeeStatus.paid),
          voucher('v_102', 'FK-102', 4500, 2500, FeeStatus.partial),
          voucher('v_103', 'FK-103', 6000, 0, FeeStatus.overdue),
        ],
      ),
    );
    financeBloc = FinanceBloc(repository: repository);
  });

  tearDown(() {
    financeBloc.close();
  });

  test('initial state should be FinanceInitial', () {
    expect(financeBloc.state, equals(FinanceInitial()));
  });

  test(
      'should emit [FinanceLoading, FinanceOverviewLoaded] when LoadFinanceOverview is added',
      () async {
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

    financeBloc.add(
        const SubmitFeePaymentEvent(voucherId: 'v_103', amountPaid: 6000.0));
  });
}
