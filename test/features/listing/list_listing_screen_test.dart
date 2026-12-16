import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/permission/workspace_permission.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_popup_menu.dart';
import 'package:roomee/features/listing/data/listing_repository.dart';
import 'package:roomee/features/listing/presentation/bloc/listing_bloc.dart';
import 'package:roomee/features/listing/presentation/screens/list_listing_screen.dart';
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
      _events.stream.where((e) => e.entity == entity);

  @override
  Stream<void> get onResync => _resyncs.stream;

  void emitEvent(RealtimeEvent event) => _events.add(event);

  @override
  void dispose() {
    _events.close();
    _resyncs.close();
  }
}

class _FakeListingRepo implements IListingRepository {
  final List<Map<String, dynamic>> queryHistory = [];
  List<ListingModel> items = [];
  ApiException? error;
  ApiException? actionError;
  final List<String> actions = [];

  @override
  Future<PaginationModel<ListingModel>> getListings(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async {
    queryHistory.add(Map<String, dynamic>.from(queryParameters ?? {}));
    if (error != null) throw error!;
    return PaginationModel(
      data: List.of(items),
      total: items.length,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<ListingModel> getListingById(String workspaceId, String id) =>
      throw UnimplementedError();

  @override
  Future<List<ListingRoomOptionModel>> getRoomOptions(String workspaceId) =>
      throw UnimplementedError();

  @override
  Future<ListingRoomSourceModel> getRoomSource(
    String workspaceId,
    String roomId,
  ) => throw UnimplementedError();

  @override
  Future<ListingModel> createListing(
    String workspaceId,
    Map<String, dynamic> data,
  ) => throw UnimplementedError();

  @override
  Future<ListingModel> updateListing(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) => throw UnimplementedError();

  @override
  Future<ListingModel> updateListingStatus(
    String workspaceId,
    String id,
    String status,
  ) async {
    actions.add('$id:$status');
    if (actionError != null) throw actionError!;
    return ListingModel(
      id: id,
      workspaceId: workspaceId,
      room: const ListingRoomModel(id: 'r-2', code: 'P102'),
      status: ListingStatus.fromValue(status),
    );
  }

  @override
  Future<ListingModel> pushListing(String workspaceId, String id) async {
    actions.add('$id:push');
    if (actionError != null) throw actionError!;
    return items.firstWhere((item) => item.id == id);
  }

  @override
  Future<void> deleteListing(String workspaceId, String id) async {
    actions.add('$id:delete');
    items = items.where((item) => item.id != id).toList();
  }
}

const _ws = WorkspaceModel(
  id: 'ws-1',
  userId: 'owner',
  name: 'Nhà trọ Hoa Sen',
  code: 'HSEN01',
  area: 100,
  provinceId: 1,
  wardId: 1,
  address: '123 Test',
  contactName: 'Lan',
  contactPhone: '0901234567',
);

const _draft = ListingModel(
  id: 'l-1',
  workspaceId: 'ws-1',
  room: ListingRoomModel(id: 'r-1', code: 'P101'),
);

const _published = ListingModel(
  id: 'l-2',
  workspaceId: 'ws-1',
  room: ListingRoomModel(id: 'r-2', code: 'P102'),
  title: 'Phòng trọ 25m²',
  rentPrice: 2800000,
  status: ListingStatus.published,
  displayState: ListingDisplayState.visible,
);

const _allPermissions = {
  Perm.listingView,
  Perm.listingCreate,
  Perm.listingEdit,
  Perm.listingDelete,
};

Widget _buildApp(
  IListingRepository repo, {
  IRealtimeClient? realtimeClient,
  Set<String> permissions = _allPermissions,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<ActiveWorkspaceCubit>(
        create: (_) => ActiveWorkspaceCubit()
          ..emit(
            const ActiveWorkspaceState(activeWorkspace: _ws, workspaces: [_ws]),
          ),
      ),
      BlocProvider<PermissionCubit>(
        create: (_) => PermissionCubit(
          initialState: PermissionState.fromList([
            WorkspacePermission(workspaceId: 'ws-1', permissions: permissions),
          ]),
        ),
      ),
      BlocProvider<ListingBloc>(
        create: (_) => ListingBloc(
          repository: repo,
          realtimeClient: realtimeClient,
          coalescerWindow: const Duration(milliseconds: 20),
        ),
      ),
    ],
    child: const MaterialApp(
      locale: Locale('vi'),
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: [Locale('vi'), Locale('en')],
      home: Scaffold(body: ListListingScreen(workspaceId: 'ws-1')),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await AppLocalizations.preload();
  });

  test('ListingModel.fromJson đọc đúng dữ liệu backend trả về', () {
    final listing = ListingModel.fromJson(const {
      'id': 'l-1',
      'workspaceId': 'ws-1',
      'room': {
        'id': 'r-1',
        'code': 'P101',
        'name': null,
        'status': 'occupied',
        'rentPrice': 3000000,
        'deposit': 3000000,
      },
      'title': 'Tin A',
      'rentPrice': 2800000,
      'availableFrom': '2027-01-15',
      'coverImageUrl': null,
      'status': 'published',
      'displayState': 'room_unavailable',
      'publishedAt': '2026-12-16T06:39:55.211Z',
      'pushedAt': '2026-12-16T06:39:55.211Z',
      'nextPushAt': '2026-12-17T06:39:55.211Z',
      'createdAt': '2026-12-16T06:39:55.211Z',
      'updatedAt': '2026-12-16T06:39:55.211Z',
    });

    expect(listing.room.status, RoomStatus.occupied);
    expect(listing.status, ListingStatus.published);
    expect(listing.displayState, ListingDisplayState.roomUnavailable);
    expect(listing.availableFrom, DateTime(2027, 1, 15));
    expect(
      listing.nextPushAt!.difference(listing.pushedAt!),
      const Duration(hours: 24),
    );
  });

  testWidgets('chưa có tin → trạng thái trống', (tester) async {
    await tester.pumpWidget(_buildApp(_FakeListingRepo()));
    await tester.pumpAndSettle();

    expect(find.text(t('listingEmptyTitle')), findsOneWidget);
  });

  testWidgets('hiện card tin nháp và tin đang đăng', (tester) async {
    final repo = _FakeListingRepo()..items = [_draft, _published];
    await tester.pumpWidget(_buildApp(repo));
    await tester.pumpAndSettle();

    expect(find.text(t('listingTotal', {'count': '2'})), findsOneWidget);
    expect(find.text(t('listingUntitled')), findsOneWidget);
    // Mỗi nhãn trạng thái xuất hiện ở chip lọc và ở card.
    expect(find.text(t('listingStatusDraft')), findsNWidgets(2));
    expect(find.text('Phòng trọ 25m²'), findsOneWidget);
    expect(find.text(t('listingStatusPublished')), findsNWidgets(2));
    // Tin nháp chưa có giá thì không hiện dòng giá.
    expect(find.textContaining('/tháng'), findsOneWidget);
    expect(find.textContaining('2.800.000'), findsOneWidget);
  });

  testWidgets('tìm kiếm gửi từ khoá và có trạng thái không tìm thấy', (
    tester,
  ) async {
    final repo = _FakeListingRepo()..items = [_published];
    await tester.pumpWidget(_buildApp(repo));
    await tester.pumpAndSettle();

    repo.items = [];
    await tester.enterText(find.byType(TextField), 'P999');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();

    expect(repo.queryHistory.last['search'], 'P999');
    expect(find.text(t('listingSearchEmptyTitle')), findsOneWidget);

    repo.items = [_published];
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(repo.queryHistory.last.containsKey('search'), isFalse);
    expect(find.text('Phòng trọ 25m²'), findsOneWidget);
  });

  testWidgets('lọc theo trạng thái', (tester) async {
    final repo = _FakeListingRepo();
    await tester.pumpWidget(_buildApp(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text(t('listingStatusHidden')));
    await tester.pumpAndSettle();
    expect(repo.queryHistory.last['status'], 'hidden');
    expect(find.text(t('listingSearchEmptyTitle')), findsOneWidget);

    await tester.tap(find.text(t('filterAll')));
    await tester.pumpAndSettle();
    expect(repo.queryHistory.last.containsKey('status'), isFalse);
  });

  testWidgets('dòng lý do không hiển thị', (tester) async {
    ListingModel listing(
      String id,
      ListingDisplayState state,
      RoomStatus room,
    ) => ListingModel(
      id: id,
      workspaceId: 'ws-1',
      room: ListingRoomModel(id: id, code: id, status: room),
      status: ListingStatus.published,
      displayState: state,
    );
    final repo = _FakeListingRepo()
      ..items = [
        listing('A', ListingDisplayState.visible, RoomStatus.available),
        listing('B', ListingDisplayState.roomUnavailable, RoomStatus.occupied),
        listing(
          'C',
          ListingDisplayState.roomUnavailable,
          RoomStatus.maintenance,
        ),
        listing('D', ListingDisplayState.roomInactive, RoomStatus.inactive),
      ];
    await tester.pumpWidget(_buildApp(repo));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.warning_amber_rounded), findsNWidgets(3));
    for (final key in [
      'listingNotVisibleOccupied',
      'listingNotVisibleMaintenance',
      'listingNotVisibleInactive',
    ]) {
      expect(find.text(t(key)), findsOneWidget, reason: key);
    }
  });

  group('đẩy tin', () {
    ListingModel pushed(
      Duration ago, {
      ListingDisplayState state = ListingDisplayState.visible,
    }) {
      final pushedAt = DateTime.now().subtract(ago);
      return ListingModel(
        id: 'l-2',
        workspaceId: 'ws-1',
        room: const ListingRoomModel(id: 'r-2', code: 'P102'),
        title: 'Phòng trọ 25m²',
        status: ListingStatus.published,
        displayState: state,
        pushedAt: pushedAt,
        nextPushAt: pushedAt.add(const Duration(hours: 24)),
      );
    }

    testWidgets('đủ 24 giờ: bấm được, gọi API rồi tải lại', (tester) async {
      final repo = _FakeListingRepo()
        ..items = [pushed(const Duration(days: 30, minutes: 1))];
      await tester.pumpWidget(_buildApp(repo));
      await tester.pumpAndSettle();
      expect(
        find.text(t('listingLastPushed', {'time': '30 ngày trước'})),
        findsOneWidget,
      );

      await tester.tap(find.text(t('listingPush')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(t('listingPushed')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(repo.actions, ['l-2:push']);
      expect(repo.queryHistory.length, 2);
    });

    testWidgets('chưa đủ 24 giờ: nút mờ, ghi số giờ còn lại', (tester) async {
      for (final (ago, hours, time) in [
        (const Duration(seconds: 5), '24', t('timeAgoRecent')),
        (const Duration(hours: 4, minutes: 30), '20', '4 giờ trước'),
        (const Duration(hours: 23, minutes: 59), '1', '23 giờ trước'),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _buildApp(_FakeListingRepo()..items = [pushed(ago)]),
        );
        await tester.pumpAndSettle();
        final button = tester.widget<AppButton>(
          find.widgetWithText(
            AppButton,
            t('listingPushAgainIn', {'count': hours}),
          ),
        );
        expect(button.onPressed, isNull);
        expect(
          find.text(t('listingLastPushed', {'time': time})),
          findsOneWidget,
        );
      }
    });

    testWidgets('tin không hiển thị hoặc thiếu quyền sửa: ẩn nút', (
      tester,
    ) async {
      const old = Duration(days: 3);
      for (final (item, permissions) in [
        (
          pushed(old, state: ListingDisplayState.roomUnavailable),
          _allPermissions,
        ),
        (pushed(old, state: ListingDisplayState.hidden), _allPermissions),
        (_draft, _allPermissions),
        (pushed(old), const {Perm.listingView}),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _buildApp(
            _FakeListingRepo()..items = [item],
            permissions: permissions,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(t('listingPush')), findsNothing);
      }
    });
  });

  testWidgets('menu theo quyền và trạng thái', (tester) async {
    Future<void> openMenu(ListingModel item, Set<String> permissions) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _buildApp(_FakeListingRepo()..items = [item], permissions: permissions),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppPopupMenu<String>));
      await tester.pumpAndSettle();
      expect(find.text(t('listingPreview')), findsOneWidget);
    }

    await openMenu(_published, const {Perm.listingView});
    for (final key in ['actionEdit', 'listingHide', 'actionDelete']) {
      expect(find.text(t(key)), findsNothing, reason: key);
    }

    await openMenu(_draft, _allPermissions);
    expect(find.text(t('actionEdit')), findsOneWidget);
    expect(find.text(t('actionDelete')), findsOneWidget);
    expect(find.text(t('listingHide')), findsNothing);
    expect(find.text(t('listingRepublish')), findsNothing);
  });

  testWidgets('ẩn tin; đăng lại lỗi thì báo lỗi và giữ danh sách', (
    tester,
  ) async {
    final repo = _FakeListingRepo()..items = [_published];
    await tester.pumpWidget(_buildApp(repo));
    await tester.pumpAndSettle();

    repo.items = [
      const ListingModel(
        id: 'l-2',
        workspaceId: 'ws-1',
        room: ListingRoomModel(id: 'r-2', code: 'P102'),
        title: 'Phòng trọ 25m²',
        status: ListingStatus.hidden,
        displayState: ListingDisplayState.hidden,
      ),
    ];
    await tester.tap(find.byType(AppPopupMenu<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('listingHide')));
    await tester.pumpAndSettle();
    expect(repo.actions, ['l-2:hidden']);
    expect(repo.queryHistory.length, 2);

    repo.actionError = ServerException(message: 'Thiếu ngày vào');
    await tester.tap(find.byType(AppPopupMenu<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('listingRepublish')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.actions.last, 'l-2:published');
    expect(find.text('Phòng trọ 25m²'), findsOneWidget);
    expect(find.text(t('retry')), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('xoá tin phải xác nhận', (tester) async {
    final repo = _FakeListingRepo()..items = [_published];
    await tester.pumpWidget(_buildApp(repo));
    await tester.pumpAndSettle();

    Future<void> tapDelete() async {
      await tester.tap(find.byType(AppPopupMenu<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('actionDelete')));
      await tester.pumpAndSettle();
    }

    await tapDelete();
    await tester.tap(find.text(t('cancel')));
    await tester.pumpAndSettle();
    expect(repo.actions, isEmpty);

    await tapDelete();
    await tester.tap(find.text(t('actionDelete')));
    await tester.pumpAndSettle();
    expect(repo.actions, ['l-2:delete']);
    expect(find.text(t('listingEmptyTitle')), findsOneWidget);
  });

  testWidgets('lỗi tải → hiện Thử lại và tải lại được', (tester) async {
    final repo = _FakeListingRepo()
      ..error = ServerException(message: 'Lỗi máy chủ');
    await tester.pumpWidget(_buildApp(repo));
    await tester.pumpAndSettle();

    expect(find.text(t('retry')), findsOneWidget);

    repo
      ..error = null
      ..items = [_published];
    await tester.tap(find.text(t('retry')));
    await tester.pumpAndSettle();

    expect(find.text('Phòng trọ 25m²'), findsOneWidget);
  });

  testWidgets('realtime: tự làm mới khi có tin mới trong đúng workspace', (
    tester,
  ) async {
    final realtime = _FakeRealtimeClient();
    addTearDown(realtime.dispose);
    final repo = _FakeListingRepo();

    await tester.pumpWidget(_buildApp(repo, realtimeClient: realtime));
    await tester.pumpAndSettle();
    expect(repo.queryHistory.length, 1);

    RealtimeEvent created(String workspaceId) => RealtimeEvent(
      entity: RealtimeEntity.listing,
      action: RealtimeAction.created,
      id: 'l-2',
      workspaceId: workspaceId,
    );

    realtime.emitEvent(created('ws-other'));
    await tester.pump(const Duration(milliseconds: 60));
    expect(repo.queryHistory.length, 1);

    repo.items = [_published];
    realtime.emitEvent(created('ws-1'));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();

    expect(repo.queryHistory.length, 2);
    expect(find.text('Phòng trọ 25m²'), findsOneWidget);
  });
}
