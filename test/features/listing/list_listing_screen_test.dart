import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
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
}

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

Widget _buildApp(IListingRepository repo, {IRealtimeClient? realtimeClient}) {
  return BlocProvider<ListingBloc>(
    create: (_) => ListingBloc(
      repository: repo,
      realtimeClient: realtimeClient,
      coalescerWindow: const Duration(milliseconds: 20),
    ),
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
    expect(find.text(t('listingStatusDraft')), findsOneWidget);
    expect(find.text('Phòng trọ 25m²'), findsOneWidget);
    expect(find.text(t('listingStatusPublished')), findsOneWidget);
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
