import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:async';

import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_draft.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_history_model.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';
import 'package:roomee/features/service_fee/data/service_fee_repository.dart';
import 'package:roomee/features/service_fee/presentation/bloc/service_fee_bloc.dart';
import 'package:roomee/features/service_fee/presentation/screens/service_fee_screen.dart';
import 'package:roomee/utils/constanst.dart';

class _FakeRealtimeClient implements IRealtimeClient {
  final StreamController<RealtimeEvent> _events =
      StreamController<RealtimeEvent>.broadcast();
  final StreamController<void> _resyncs = StreamController<void>.broadcast();

  @override
  bool get isConnected => true;

  @override
  String? get socketId => 'fake-socket-1';

  @override
  Future<void> connect() async {}

  @override
  void disconnect() {}

  @override
  Stream<RealtimeEvent> on(String entity) =>
      _events.stream.where((event) => event.entity == entity);

  @override
  Stream<void> get onResync => _resyncs.stream;

  void emitEvent(RealtimeEvent event) => _events.add(event);

  @override
  void dispose() {
    _events.close();
    _resyncs.close();
  }
}

class _FakeServiceFeeRepository implements IServiceFeeRepository {
  _FakeServiceFeeRepository(this.fees);

  List<ServiceFeeModel> fees;
  int batchCalls = 0;
  List<ServiceFeeDraft>? lastPayload;
  List<ServiceFeeHistoryModel> history = const [];

  @override
  Future<List<ServiceFeeModel>> getServiceFees(String workspaceId) async =>
      List<ServiceFeeModel>.from(fees);

  @override
  Future<List<ServiceFeeHistoryModel>> getHistory(
    String workspaceId,
    String serviceFeeId,
  ) async => history;

  @override
  Future<List<ServiceFeeModel>> batchSave(
    String workspaceId,
    List<ServiceFeeDraft> drafts,
  ) async {
    batchCalls++;
    lastPayload = drafts;
    return List<ServiceFeeModel>.from(fees);
  }
}

ServiceFeeModel _fee({
  required String id,
  required String name,
  ServiceFeeChargeType chargeType = ServiceFeeChargeType.perRoom,
  String? unit,
  int price = 0,
  bool isSystem = true,
  bool isActive = true,
  int historyCount = 0,
}) {
  return ServiceFeeModel(
    id: id,
    name: name,
    chargeType: chargeType,
    unit: unit,
    price: price,
    isSystem: isSystem,
    isActive: isActive,
    historyCount: historyCount,
  );
}

Widget _buildTestApp(
  IServiceFeeRepository repository, {
  required ServiceFeeBloc bloc,
}) {
  return BlocProvider<ServiceFeeBloc>.value(
    value: bloc,
    child: MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
      home: const Scaffold(
        body: ServiceFeeScreen(workspaceId: 'ws-1', embedded: true),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await AppLocalizations.preload();
  });

  test('toPayload: chuẩn hoá unit/note và payload xoá mềm', () {
    final draft = ServiceFeeDraft(
      id: 'fee-1',
      key: 'fee-1',
      name: ' Wifi ',
      chargeType: ServiceFeeChargeType.perRoom,
      unit: 'tháng',
      priceText: '100.000',
      note: '   ',
      isActive: false,
      updatedAt: DateTime.utc(2026, 1, 10, 9, 12),
    );

    expect(draft.toPayload(), {
      'id': 'fee-1',
      'updatedAt': '2026-01-10T09:12:00.000Z',
      'name': 'Wifi',
      'chargeType': 'per_room',
      'unit': null,
      'price': 100000,
      'note': null,
      'isActive': false,
    });

    expect(draft.copyWith(deleted: true).toPayload(), {
      'id': 'fee-1',
      'updatedAt': '2026-01-10T09:12:00.000Z',
      'deleted': true,
    });

    final created = ServiceFeeDraft.empty('new-1').copyWith(
      name: 'Gửi xe',
      chargeType: ServiceFeeChargeType.byQuantity,
      unit: ' xe ',
      priceText: '50.000',
    );
    expect(created.toPayload(), {
      'name': 'Gửi xe',
      'chargeType': 'by_quantity',
      'unit': 'xe',
      'price': 50000,
      'note': null,
      'isActive': true,
    });
  });

  testWidgets('chế độ xem: card chỉ đọc + preview theo kiểu tính', (
    tester,
  ) async {
    final repository = _FakeServiceFeeRepository([
      _fee(
        id: 'fee-1',
        name: 'Tiền điện',
        chargeType: ServiceFeeChargeType.byMeter,
        unit: 'kWh',
        price: 4000,
      ),
      _fee(id: 'fee-2', name: 'Wifi', price: 100000),
    ]);

    await tester.pumpWidget(
      _buildTestApp(repository, bloc: ServiceFeeBloc(repository: repository)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tiền điện'), findsOneWidget);
    expect(find.text('4.000 đ/kWh'), findsOneWidget);
    expect(find.text('100.000 đ/phòng/tháng'), findsOneWidget);
    expect(find.text('Chưa thiết lập giá'), findsNothing);

    final fields = tester.widgetList<AppTextField>(find.byType(AppTextField));
    expect(fields, isNotEmpty);
    expect(fields.every((field) => field.enabled == false), isTrue);
  });

  testWidgets('chế độ sửa: input bật, phí hệ thống không có nút xoá', (
    tester,
  ) async {
    final repository = _FakeServiceFeeRepository([
      _fee(
        id: 'fee-1',
        name: 'Tiền điện',
        chargeType: ServiceFeeChargeType.byMeter,
        unit: 'kWh',
        price: 4000,
      ),
      _fee(id: 'fee-2', name: 'Gửi xe', isSystem: false),
    ]);
    final bloc = ServiceFeeBloc(repository: repository);

    await tester.pumpWidget(_buildTestApp(repository, bloc: bloc));
    await tester.pumpAndSettle();

    bloc.add(const ServiceFeeEnterEditEvent());
    await tester.pumpAndSettle();

    final fields = tester.widgetList<AppTextField>(find.byType(AppTextField));
    expect(fields.every((field) => field.enabled), isTrue);
    // 4 phí hệ thống không có nút xoá, chỉ phí tự tạo mới có.
    expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);
  });

  testWidgets('phí không áp dụng: badge "Không áp dụng" và ẩn dòng preview', (
    tester,
  ) async {
    final repository = _FakeServiceFeeRepository([
      _fee(id: 'fee-1', name: 'Wifi', price: 100000, isActive: false),
    ]);

    await tester.pumpWidget(
      _buildTestApp(repository, bloc: ServiceFeeBloc(repository: repository)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Không áp dụng'), findsOneWidget);
    expect(find.text('100.000 đ/phòng/tháng'), findsNothing);
  });

  testWidgets('phí không áp dụng: không bắt đơn giá, Xác nhận gọi API', (
    tester,
  ) async {
    final repository = _FakeServiceFeeRepository([
      _fee(
        id: 'fee-1',
        name: 'Wifi',
        chargeType: ServiceFeeChargeType.byMeter,
        unit: 'kWh',
        price: 0,
        isActive: false,
      ),
    ]);
    final bloc = ServiceFeeBloc(repository: repository);

    await tester.pumpWidget(_buildTestApp(repository, bloc: bloc));
    await tester.pumpAndSettle();

    bloc.add(const ServiceFeeEnterEditEvent());
    await tester.pumpAndSettle();

    bloc.add(const ServiceFeeConfirmEvent());
    await tester.pumpAndSettle();

    expect(find.text('Vui lòng nhập đơn giá'), findsNothing);
    expect(repository.batchCalls, 1);
  });

  testWidgets(
    'đang sửa mà có realtime → banner cảnh báo nổi bật + nút Tải lại',
    (tester) async {
      final realtime = _FakeRealtimeClient();
      final repository = _FakeServiceFeeRepository([
        _fee(id: 'fee-1', name: 'Wifi', price: 100000),
      ]);
      final bloc = ServiceFeeBloc(
        repository: repository,
        realtimeClient: realtime,
      );

      await tester.pumpWidget(_buildTestApp(repository, bloc: bloc));
      await tester.pumpAndSettle();

      bloc.add(const ServiceFeeEnterEditEvent());
      await tester.pumpAndSettle();

      realtime.emitEvent(
        const RealtimeEvent(
          entity: RealtimeEntity.serviceFee,
          action: RealtimeAction.bulkChanged,
          workspaceId: 'ws-1',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dữ liệu đã thay đổi'), findsOneWidget);
      expect(
        find.text('Dữ liệu vừa được thay đổi ở thiết bị khác.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.text('Tải lại'), findsOneWidget);

      await tester.tap(find.text('Tải lại'));
      await tester.pumpAndSettle();
      expect(find.text('Dữ liệu đã thay đổi'), findsNothing);
    },
  );

  testWidgets('icon Lịch sử chỉ hiện khi historyCount > 0 (chế độ xem)', (
    tester,
  ) async {
    final repository = _FakeServiceFeeRepository([
      _fee(id: 'fee-1', name: 'Wifi', price: 100000, historyCount: 0),
      _fee(id: 'fee-2', name: 'Tiền điện', price: 4000, historyCount: 3),
    ]);

    await tester.pumpWidget(
      _buildTestApp(repository, bloc: ServiceFeeBloc(repository: repository)),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.history_rounded), findsOneWidget);
  });

  testWidgets('thiếu đơn vị với by_meter → báo lỗi tại card, không gọi API', (
    tester,
  ) async {
    final repository = _FakeServiceFeeRepository([
      _fee(
        id: 'fee-1',
        name: 'Tiền điện',
        chargeType: ServiceFeeChargeType.byMeter,
        unit: 'kWh',
        price: 4000,
      ),
    ]);
    final bloc = ServiceFeeBloc(repository: repository);

    await tester.pumpWidget(_buildTestApp(repository, bloc: bloc));
    await tester.pumpAndSettle();

    bloc.add(const ServiceFeeEnterEditEvent());
    await tester.pumpAndSettle();

    // Chọn ô đơn vị theo label (dropdown kiểu tính cũng là AppTextField bên trong).
    final unitField = find.byWidgetPredicate(
      (widget) =>
          widget is AppTextField &&
          widget.labelText == t('fields.serviceFeeUnit'),
    );
    expect(unitField, findsOneWidget);
    await tester.enterText(unitField, '');
    await tester.pumpAndSettle();

    bloc.add(const ServiceFeeConfirmEvent());
    await tester.pumpAndSettle();

    expect(find.text('Vui lòng nhập đơn vị'), findsOneWidget);
    expect(repository.batchCalls, 0);
  });

  testWidgets('xoá phí đã lưu: card biến mất và payload có deleted: true', (
    tester,
  ) async {
    final repository = _FakeServiceFeeRepository([
      _fee(id: 'fee-1', name: 'Wifi', price: 100000),
      _fee(id: 'fee-2', name: 'Gửi xe', price: 50000, isSystem: false),
    ]);
    final bloc = ServiceFeeBloc(repository: repository);

    await tester.pumpWidget(_buildTestApp(repository, bloc: bloc));
    await tester.pumpAndSettle();

    bloc.add(const ServiceFeeEnterEditEvent());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Gửi xe'), findsNothing);
    expect(find.text(t('serviceFeeCount', {'count': '1'})), findsOneWidget);

    bloc.add(const ServiceFeeConfirmEvent());
    await tester.pumpAndSettle();

    expect(repository.batchCalls, 1);
    expect(repository.lastPayload!.last.toPayload(), {
      'id': 'fee-2',
      'deleted': true,
    });
  });

  testWidgets('xoá card mới tạo: bỏ hẳn, không gửi lên server', (tester) async {
    final repository = _FakeServiceFeeRepository([
      _fee(id: 'fee-1', name: 'Wifi', price: 100000),
    ]);
    final bloc = ServiceFeeBloc(repository: repository);

    await tester.pumpWidget(_buildTestApp(repository, bloc: bloc));
    await tester.pumpAndSettle();

    bloc.add(const ServiceFeeEnterEditEvent());
    bloc.add(const ServiceFeeAddCardEvent());
    await tester.pumpAndSettle();

    bloc.add(const ServiceFeeRemoveCardEvent('new-1'));
    bloc.add(const ServiceFeeConfirmEvent());
    await tester.pumpAndSettle();

    expect(repository.lastPayload, hasLength(1));
  });

  testWidgets('phí không áp dụng: đơn vị quá 20 ký tự vẫn báo lỗi', (
    tester,
  ) async {
    final repository = _FakeServiceFeeRepository([
      _fee(
        id: 'fee-1',
        name: 'Tiền điện',
        chargeType: ServiceFeeChargeType.byMeter,
        unit: 'x' * 21,
        isActive: false,
      ),
    ]);
    final bloc = ServiceFeeBloc(repository: repository);

    await tester.pumpWidget(_buildTestApp(repository, bloc: bloc));
    await tester.pumpAndSettle();

    bloc.add(const ServiceFeeEnterEditEvent());
    bloc.add(const ServiceFeeConfirmEvent());
    await tester.pumpAndSettle();

    expect(repository.batchCalls, 0);
  });
}
