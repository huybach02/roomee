import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_draft.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_history_model.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';
import 'package:roomee/features/service_fee/data/service_fee_repository.dart';
import 'package:roomee/features/service_fee/presentation/bloc/service_fee_history_cubit.dart';
import 'package:roomee/features/service_fee/presentation/widgets/service_fee_history_sheet.dart';
import 'package:roomee/utils/constanst.dart';

class _FakeHistoryRepository implements IServiceFeeRepository {
  _FakeHistoryRepository(this.history);

  final List<ServiceFeeHistoryModel> history;

  @override
  Future<List<ServiceFeeModel>> getServiceFees(String workspaceId) async =>
      const [];

  @override
  Future<List<ServiceFeeModel>> batchSave(
    String workspaceId,
    List<ServiceFeeDraft> drafts,
  ) async => const [];

  @override
  Future<List<ServiceFeeHistoryModel>> getHistory(
    String workspaceId,
    String serviceFeeId,
  ) async => history;
}

Widget _buildSheet(IServiceFeeRepository repository) {
  return BlocProvider<ServiceFeeHistoryCubit>(
    create: (_) => ServiceFeeHistoryCubit(
      workspaceId: 'ws-1',
      serviceFeeId: 'fee-1',
      repository: repository,
    )..load(),
    child: MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
      home: const Scaffold(body: ServiceFeeHistorySheet(feeName: 'Tiền điện')),
    ),
  );
}

void main() {
  setUpAll(() async {
    await AppLocalizations.preload();
  });

  testWidgets('chỉ đổi giá → "4.000 đ → 5.000 đ/kWh" + người đổi', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildSheet(
        _FakeHistoryRepository([
          ServiceFeeHistoryModel(
            id: 'h1',
            priceBefore: 4000,
            priceAfter: 5000,
            unitBefore: 'kWh',
            unitAfter: 'kWh',
            chargeTypeBefore: ServiceFeeChargeType.byMeter,
            chargeTypeAfter: ServiceFeeChargeType.byMeter,
            changedByName: 'Huy Bách',
            createdAt: DateTime(2026, 12, 13, 10, 30),
          ),
        ]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lịch sử thay đổi giá'), findsOneWidget);
    expect(find.text('4.000 đ → 5.000 đ/kWh'), findsOneWidget);
    expect(find.textContaining('Huy Bách'), findsOneWidget);
  });

  testWidgets('đổi kiểu tính → hiện đầy đủ kiểu + đơn vị 2 bên', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildSheet(
        _FakeHistoryRepository([
          ServiceFeeHistoryModel(
            id: 'h2',
            priceBefore: 3500,
            priceAfter: 100000,
            unitBefore: 'kWh',
            unitAfter: null,
            chargeTypeBefore: ServiceFeeChargeType.byMeter,
            chargeTypeAfter: ServiceFeeChargeType.perRoom,
            changedByName: 'Huy Bách',
          ),
        ]),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Theo chỉ số đồng hồ (kWh) 3.500 đ → Theo phòng 100.000 đ'),
      findsOneWidget,
    );
  });

  testWidgets('chưa có thay đổi → empty state', (tester) async {
    await tester.pumpWidget(_buildSheet(_FakeHistoryRepository(const [])));
    await tester.pumpAndSettle();

    expect(find.text('Chưa có thay đổi giá nào.'), findsOneWidget);
  });
}
