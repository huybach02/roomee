import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/permission/permission_route_guard.dart';
import 'package:roomee/core/permission/workspace_permission.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_image_picker.dart';
import 'package:roomee/core/widgets/app_popup_menu.dart';
import 'package:roomee/features/general/data/general_repository.dart';
import 'package:roomee/features/listing/data/listing_repository.dart';
import 'package:roomee/features/listing/presentation/bloc/listing_bloc.dart';
import 'package:roomee/features/listing/presentation/screens/list_listing_screen.dart';
import 'package:roomee/features/listing/presentation/screens/listing_form_screen.dart';
import 'package:roomee/features/listing/presentation/screens/listing_preview_screen.dart';
import 'package:roomee/features/room/data/room_repository.dart';
import 'package:roomee/utils/constanst.dart';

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

Map<String, dynamic> _sourceJson({
  required String code,
  String status = 'available',
  int rentPrice = 3000000,
  double area = 25,
  List<String> images = const ['room/a.jpg', 'room/b.jpg'],
}) => {
  'room': {
    'id': 'r-$code',
    'code': code,
    'name': null,
    'status': status,
    'rentPrice': rentPrice,
    'deposit': 1000000,
  },
  'detail': {
    'title': 'Phòng trọ $code',
    'description': 'Mô tả $code',
    'rentPrice': rentPrice,
    'deposit': 1000000,
    'availableFrom': null,
    'minLeaseMonths': null,
    'genderPreference': 'any',
    'pushedAt': null,
    'images': [
      for (final path in images) {'path': path, 'url': 'https://x.test/$path'},
    ],
    'room': {
      'floor': 1,
      'area': area,
      'maxOccupants': 3,
      'amenities': [
        {
          'id': 'a-1',
          'code': 'wifi',
          'name': 'WiFi miễn phí',
          'nameEn': 'Free Wi-Fi',
          'icon': 'wifi',
          'category': 'in_room',
          'sortOrder': 1,
        },
      ],
      'customAmenities': ['Máy sấy'],
    },
    'serviceFees': [
      {
        'name': 'Tiền điện',
        'chargeType': 'by_meter',
        'unit': 'kWh',
        'price': 3500,
      },
      {'name': 'Wifi', 'chargeType': 'per_room', 'unit': null, 'price': 0},
    ],
    'workspace': {
      'id': 'ws-1',
      'name': 'Nhà trọ Hoa Sen',
      'type': 'rented_room',
      'icon': null,
      'color': null,
      'description': null,
      'images': <dynamic>[],
      'address': '123 Test',
      'province': {
        'id': 1,
        'code': 1,
        'fullName': 'Thành phố Hà Nội',
        'fullNameEn': null,
        'codeName': 'ha_noi',
      },
      'ward': {
        'id': 1,
        'code': 4,
        'fullName': 'Phường Ba Đình',
        'fullNameEn': null,
        'codeName': 'ba_dinh',
      },
      'contactName': 'Lan',
      'contactPhone': '0901234567',
      'contactZalo': null,
    },
  },
};

class _FakeListingRepo implements IListingRepository {
  final Map<String, Map<String, dynamic>> sources = {
    'r-P101': _sourceJson(code: 'P101'),
    'r-P102': _sourceJson(code: 'P102', status: 'occupied', rentPrice: 5000000),
  };
  final List<Map<String, dynamic>> created = [];
  final List<Map<String, dynamic>> updated = [];
  ListingStatus detailStatus = ListingStatus.draft;
  String detailRoomKey = 'r-P101';
  List<ListingModel> listings = const [];
  bool failRooms = false;
  bool failSource = false;
  ApiException? createError;

  @override
  Future<List<ListingRoomOptionModel>> getRoomOptions(
    String workspaceId,
  ) async {
    if (failRooms) throw ServerException(message: 'lỗi');
    return const [
      ListingRoomOptionModel(id: 'r-P101', code: 'P101', floor: 1),
      ListingRoomOptionModel(
        id: 'r-P102',
        code: 'P102',
        name: 'Phòng góc',
        status: RoomStatus.occupied,
      ),
      ListingRoomOptionModel(id: 'r-P103', code: 'P103', listingId: 'l-9'),
      ListingRoomOptionModel(
        id: 'r-P104',
        code: 'P104',
        status: RoomStatus.inactive,
      ),
    ];
  }

  @override
  Future<ListingRoomSourceModel> getRoomSource(
    String workspaceId,
    String roomId,
  ) async {
    if (failSource) throw ServerException(message: 'lỗi');
    return ListingRoomSourceModel.fromJson(sources[roomId]!);
  }

  @override
  Future<ListingModel> createListing(
    String workspaceId,
    Map<String, dynamic> data,
  ) async {
    if (createError != null) throw createError!;
    created.add(data);
    return ListingModel(
      id: 'l-1',
      workspaceId: 'ws-1',
      room: const ListingRoomModel(id: 'r-P101', code: 'P101'),
      status: ListingStatus.fromValue(data['status'] as String?),
    );
  }

  @override
  Future<PaginationModel<ListingModel>> getListings(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async => PaginationModel(
    data: listings,
    total: created.length,
    page: 1,
    limit: 20,
    totalPages: 1,
  );

  @override
  Future<ListingModel> getListingById(String workspaceId, String id) async =>
      ListingModel(
        id: id,
        workspaceId: workspaceId,
        room: ListingRoomModel.fromJson(
          sources[detailRoomKey]!['room'] as Map<String, dynamic>,
        ),
        status: detailStatus,
        detail: ListingDetailModel.fromJson(
          sources[detailRoomKey]!['detail'] as Map<String, dynamic>,
        ),
      );

  @override
  Future<ListingModel> updateListing(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) async {
    updated.add(data);
    return ListingModel(
      id: id,
      workspaceId: workspaceId,
      room: const ListingRoomModel(id: 'r-P101', code: 'P101'),
      status: data['status'] == null
          ? detailStatus
          : ListingStatus.fromValue(data['status'] as String),
    );
  }

  @override
  Future<ListingModel> updateListingStatus(
    String workspaceId,
    String id,
    String status,
  ) => throw UnimplementedError();

  @override
  Future<ListingModel> pushListing(String workspaceId, String id) =>
      throw UnimplementedError();

  @override
  Future<void> deleteListing(String workspaceId, String id) =>
      throw UnimplementedError();
}

class _FakeRoomRepo implements IRoomRepository {
  @override
  Future<RoomModel> getRoomById(String workspaceId, String id) async =>
      RoomModel(id: id, workspaceId: workspaceId, code: 'P101');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUploadRepo implements IImageUploadRepository {
  final List<(String?, String?)> calls = [];

  @override
  Future<List<ImageModel>> uploadImages(
    List<File> files, {
    String? workspaceId,
    String? scope,
    ProgressCallback? onSendProgress,
  }) async {
    calls.add((workspaceId, scope));
    return const [];
  }
}

/// Danh sách tin → push form, giống luồng thật trong app.
Widget _buildApp(
  _FakeListingRepo repo, {
  Set<String> permissions = const {
    Perm.listingView,
    Perm.listingCreate,
    Perm.listingEdit,
    Perm.roomView,
    Perm.roomEdit,
  },
  VoidCallback? onEditRoom,
  _FakeUploadRepo? uploadRepo,
}) {
  final router = GoRouter(
    redirect: permissionRedirect,
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: BlocProvider<ListingBloc>(
            create: (_) => ListingBloc(repository: repo),
            child: const ListListingScreen(workspaceId: 'ws-1'),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.wrapper,
        builder: (_, _) => const Scaffold(body: Text('wrapper')),
      ),
      GoRoute(
        path: AppRoutes.createListing,
        builder: (_, _) => BlocProvider<ListingBloc>(
          create: (_) => ListingBloc(repository: repo),
          child: ListingFormScreen(
            workspaceId: 'ws-1',
            listingRepository: repo,
            roomRepository: _FakeRoomRepo(),
            imageUploadRepository: uploadRepo ?? _FakeUploadRepo(),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.editListing,
        builder: (_, state) => BlocProvider<ListingBloc>(
          create: (_) => ListingBloc(repository: repo),
          child: ListingFormScreen(
            workspaceId: 'ws-1',
            listingId:
                (state.extra as Map<String, dynamic>)['listingId'] as String,
            listingRepository: repo,
            roomRepository: _FakeRoomRepo(),
            imageUploadRepository: _FakeUploadRepo(),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.previewListing,
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>;
          return ListingPreviewScreen(
            workspaceId: extra['workspaceId'] as String,
            listingId: extra['listingId'] as String?,
            detail: extra['detail'] as ListingDetailModel?,
            listingRepository: repo,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.editRoom,
        builder: (context, _) => Scaffold(
          body: TextButton(
            onPressed: () {
              onEditRoom?.call();
              context.pop(true);
            },
            child: const Text('lưu phòng'),
          ),
        ),
      ),
    ],
  );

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
    ],
    child: MaterialApp.router(
      locale: const Locale('vi'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
      routerConfig: router,
    ),
  );
}

Finder _field(String labelKey) =>
    find.widgetWithText(TextFormField, t(labelKey));

String _textOf(WidgetTester tester, String labelKey) =>
    tester.widget<TextFormField>(_field(labelKey)).controller!.text;

Future<void> _openForm(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
  await tester.tap(find.text(t('listingAdd')).first);
  await tester.pumpAndSettle();
}

Future<void> _openEdit(WidgetTester tester, _FakeListingRepo repo) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  repo.listings = const [
    ListingModel(
      id: 'l-1',
      workspaceId: 'ws-1',
      room: ListingRoomModel(id: 'r-P101', code: 'P101'),
    ),
  ];
  await tester.pumpWidget(_buildApp(repo));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(AppPopupMenu<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t('actionEdit')));
  await tester.pumpAndSettle();
}

Future<void> _pickRoom(WidgetTester tester, String label) async {
  await tester.tap(_field('fields.listingRoom'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, label));
  await tester.pumpAndSettle();
}

AppImagePicker _picker(WidgetTester tester) =>
    tester.widget<AppImagePicker>(find.byType(AppImagePicker));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLocalizations.preload();
  });

  testWidgets('mới mở chỉ có ô chọn phòng; chọn xong thì fill đủ field', (
    tester,
  ) async {
    await _openForm(tester, _buildApp(_FakeListingRepo()));

    expect(_field('fields.listingRoom'), findsOneWidget);
    expect(_field('fields.listingTitle'), findsNothing);
    expect(find.text(t('listingSaveDraft')), findsNothing);

    await _pickRoom(tester, 'P101 - Tầng 1');

    expect(_textOf(tester, 'fields.listingRoom'), 'P101 - Tầng 1');
    expect(_textOf(tester, 'fields.listingTitle'), 'Phòng trọ P101');
    expect(_textOf(tester, 'fields.listingDescription'), 'Mô tả P101');
    expect(_textOf(tester, 'fields.rentPrice'), '3.000.000');
    expect(_textOf(tester, 'fields.deposit'), '1.000.000');
    expect(find.text('25 m²'), findsOneWidget);
    expect(find.text('WiFi miễn phí'), findsOneWidget);
    expect(find.text('Máy sấy'), findsOneWidget);
    expect(find.text('3.500 đ/kWh'), findsOneWidget);
    expect(find.text(t('listingFeeMissingPrice')), findsOneWidget);
    expect(
      find.text('123 Test, Phường Ba Đình, Thành phố Hà Nội'),
      findsOneWidget,
    );
    expect(find.text(t('listingSaveDraft')), findsOneWidget);
  });

  testWidgets('phòng đã có tin / ngưng sử dụng bị khoá kèm lý do', (
    tester,
  ) async {
    await _openForm(tester, _buildApp(_FakeListingRepo()));
    await tester.tap(_field('fields.listingRoom'));
    await tester.pumpAndSettle();

    for (final (code, reason) in [
      ('P103', t('listingRoomHasListing')),
      ('P104', t('roomStatusInactive')),
    ]) {
      final tile = find.widgetWithText(ListTile, code);
      expect(tester.widget<ListTile>(tile).enabled, isFalse);
      expect(
        find.descendant(of: tile, matching: find.text(reason)),
        findsOneWidget,
      );
    }
  });

  testWidgets('lưu nháp gửi đúng dữ liệu rồi quay về danh sách', (
    tester,
  ) async {
    final repo = _FakeListingRepo();
    await _openForm(tester, _buildApp(repo));
    await _pickRoom(tester, 'P101 - Tầng 1');

    await tester.enterText(_field('fields.listingTitle'), '  Tin A  ');
    await tester.enterText(_field('fields.listingDescription'), '');
    await tester.enterText(_field('fields.rentPrice'), '2800000');
    await tester.enterText(_field('fields.listingMinLease'), '6');
    await tester.tap(find.text(t('genderFemale')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('listingSaveDraft')));
    await tester.pumpAndSettle();

    expect(repo.created.single, {
      'roomId': 'r-P101',
      'title': 'Tin A',
      'description': null,
      'rentPrice': 2800000,
      'deposit': 1000000,
      'availableFrom': null,
      'minLeaseMonths': 6,
      'genderPreference': 'female',
      'images': ['room/a.jpg', 'room/b.jpg'],
      'status': 'draft',
    });
    expect(find.byType(ListingFormScreen), findsNothing);
    expect(find.text(t('listingTotal', {'count': '1'})), findsOneWidget);
  });

  testWidgets('đăng tin: ảnh theo thứ tự đã chọn, ảnh bìa đứng đầu', (
    tester,
  ) async {
    final repo = _FakeListingRepo();
    await _openForm(tester, _buildApp(repo));
    await _pickRoom(tester, 'P101 - Tầng 1');

    await tester.tap(find.byTooltip(t('imagePickerSetCover')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('listingPublish')));
    await tester.pump();
    await tester.pump();
    expect(find.text(t('listingPublished')), findsOneWidget);
    await tester.pumpAndSettle();

    expect(repo.created.single['images'], ['room/b.jpg', 'room/a.jpg']);
    expect(repo.created.single['status'], 'published');
    expect(find.byType(ListingFormScreen), findsNothing);
  });

  testWidgets('thiếu điều kiện: không đăng được nhưng vẫn lưu nháp được', (
    tester,
  ) async {
    final repo = _FakeListingRepo()
      ..sources['r-P101'] = _sourceJson(code: 'P101', images: const []);
    await _openForm(tester, _buildApp(repo));
    await _pickRoom(tester, 'P101 - Tầng 1');
    await tester.enterText(_field('fields.listingTitle'), '');
    await tester.enterText(_field('fields.listingDescription'), '');
    await tester.enterText(_field('fields.rentPrice'), '0');
    expect(find.text(t('validateErrors.listingImageRequired')), findsNothing);

    await tester.tap(find.text(t('listingPublish')));
    await tester.pumpAndSettle();

    expect(repo.created, isEmpty);
    expect(find.text(t('validateErrors.fieldRequired')), findsNWidgets(2));
    expect(find.text(t('validateErrors.listingPriceRequired')), findsOneWidget);
    expect(find.text(t('validateErrors.listingImageRequired')), findsOneWidget);

    await tester.tap(find.text(t('listingSaveDraft')));
    await tester.pumpAndSettle();
    expect(repo.created.single['status'], 'draft');
    expect(repo.created.single['images'], isEmpty);
  });

  testWidgets('phòng đang có người thuê: đăng tin phải chọn ngày vào', (
    tester,
  ) async {
    final repo = _FakeListingRepo();
    await _openForm(tester, _buildApp(repo));
    await _pickRoom(tester, 'P102 - Phòng góc');

    await tester.tap(find.text(t('listingPublish')));
    await tester.pumpAndSettle();
    expect(repo.created, isEmpty);
    expect(find.text(t('validateErrors.fieldRequired')), findsOneWidget);

    await tester.tap(_field('fields.listingAvailableFrom'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('listingPublish')));
    await tester.pumpAndSettle();
    expect(repo.created.single['availableFrom'], isNotNull);
  });

  testWidgets('upload ảnh vào thư mục tin đăng; đang upload thì chưa cho lưu', (
    tester,
  ) async {
    final repo = _FakeListingRepo();
    final uploadRepo = _FakeUploadRepo();
    await _openForm(tester, _buildApp(repo, uploadRepo: uploadRepo));
    await _pickRoom(tester, 'P101 - Tầng 1');

    await _picker(tester).customUploader!([]);
    expect(uploadRepo.calls.single, ('ws-1', 'listing'));

    _picker(tester).onUploadingChanged!(true);
    for (final action in [
      'listingPreview',
      'listingPublish',
      'listingSaveDraft',
    ]) {
      await tester.tap(find.text(t(action)));
      await tester.pumpAndSettle();
    }
    expect(repo.created, isEmpty);
    expect(find.byType(ListingPreviewScreen), findsNothing);

    _picker(tester).onUploadingChanged!(false);
    await tester.tap(find.text(t('listingPublish')));
    await tester.pumpAndSettle();
    expect(repo.created, hasLength(1));
  });

  testWidgets('xem trước nội dung chưa lưu, quay lại không mất dữ liệu', (
    tester,
  ) async {
    final repo = _FakeListingRepo();
    await _openForm(tester, _buildApp(repo));
    await _pickRoom(tester, 'P101 - Tầng 1');
    await tester.enterText(_field('fields.listingTitle'), 'Tin A');
    await tester.enterText(_field('fields.rentPrice'), '2800000');
    await tester.tap(find.byTooltip(t('imagePickerSetCover')));
    await tester.pumpAndSettle();

    await tester.tap(find.text(t('listingPreview')));
    await tester.pumpAndSettle();
    final detail = tester
        .widget<ListingPreviewScreen>(find.byType(ListingPreviewScreen))
        .detail!;
    expect(detail.images.map((i) => i.path), ['room/b.jpg', 'room/a.jpg']);
    expect(find.text('Tin A'), findsOneWidget);
    expect(find.text('2.800.000 đ/tháng'), findsOneWidget);
    expect(repo.created, isEmpty);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();
    expect(_textOf(tester, 'fields.listingTitle'), 'Tin A');
    expect(_textOf(tester, 'fields.rentPrice'), '2.800.000');
    expect(_picker(tester).initialImages.first.path, 'room/b.jpg');
  });

  testWidgets('chạm card trong danh sách → mở xem trước theo id', (
    tester,
  ) async {
    final repo = _FakeListingRepo()
      ..listings = const [
        ListingModel(
          id: 'l-1',
          workspaceId: 'ws-1',
          room: ListingRoomModel(id: 'r-P101', code: 'P101'),
          title: 'Tin trong danh sách',
        ),
      ];
    await tester.pumpWidget(_buildApp(repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tin trong danh sách'));
    await tester.pumpAndSettle();

    expect(find.byType(ListingPreviewScreen), findsOneWidget);
    expect(find.text('Phòng trọ P101'), findsOneWidget);
  });

  testWidgets('gỡ ảnh khỏi phòng khi đang tạo tin: bỏ ảnh đó, giữ ảnh khác', (
    tester,
  ) async {
    final repo = _FakeListingRepo();
    await _openForm(
      tester,
      _buildApp(
        repo,
        onEditRoom: () => repo.sources['r-P101'] = _sourceJson(
          code: 'P101',
          images: const ['room/b.jpg'],
        ),
      ),
    );
    await _pickRoom(tester, 'P101 - Tầng 1');
    _picker(tester).onImagesChanged!(const [
      ImageModel(path: 'room/a.jpg', url: ''),
      ImageModel(path: 'new/c.jpg', url: ''),
      ImageModel(path: 'room/b.jpg', url: ''),
    ]);

    await tester.tap(find.byTooltip(t('listingEditRoomInfo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('lưu phòng'));
    await tester.pumpAndSettle();
    expect(
      find.text(t('imagePickerCount', {'count': '2', 'max': '10'})),
      findsOneWidget,
    );

    await tester.tap(find.text(t('listingPublish')));
    await tester.pumpAndSettle();
    expect(repo.created.single['images'], ['new/c.jpg', 'room/b.jpg']);
  });

  testWidgets('chọn ngày vào rồi xoá được', (tester) async {
    final repo = _FakeListingRepo();
    await _openForm(tester, _buildApp(repo));
    await _pickRoom(tester, 'P101 - Tầng 1');

    await tester.tap(_field('fields.listingAvailableFrom'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(_textOf(tester, 'fields.listingAvailableFrom'), isNotEmpty);

    await tester.tap(find.byTooltip(t('listingClearDate')));
    await tester.pumpAndSettle();
    expect(_textOf(tester, 'fields.listingAvailableFrom'), isEmpty);

    await tester.tap(find.text(t('listingSaveDraft')));
    await tester.pumpAndSettle();
    expect(repo.created.single['availableFrom'], isNull);
  });

  testWidgets('dữ liệu vượt giới hạn thì không gửi', (tester) async {
    final repo = _FakeListingRepo();
    await _openForm(tester, _buildApp(repo));
    await _pickRoom(tester, 'P101 - Tầng 1');

    await tester.enterText(_field('fields.listingMinLease'), '61');
    await tester.enterText(_field('fields.rentPrice'), '1000000001');
    await tester.tap(find.text(t('listingSaveDraft')));
    await tester.pumpAndSettle();

    expect(repo.created, isEmpty);
    expect(find.text(t('validateErrors.amountOutOfRange')), findsOneWidget);
    expect(
      find.text(t('validateErrors.minLeaseOutOfRange', {'max': '60'})),
      findsOneWidget,
    );
  });

  testWidgets('lưu lỗi → giữ nguyên form và nội dung', (tester) async {
    final repo = _FakeListingRepo()
      ..createError = ServerException(message: 'Phòng đã có tin đăng');
    await _openForm(tester, _buildApp(repo));
    await _pickRoom(tester, 'P101 - Tầng 1');
    await tester.enterText(_field('fields.listingTitle'), 'Tin A');
    await tester.tap(find.text(t('listingSaveDraft')));
    await tester.pump();
    await tester.pump();

    expect(find.text('Phòng đã có tin đăng'), findsOneWidget);
    expect(_textOf(tester, 'fields.listingTitle'), 'Tin A');
    await tester.pumpAndSettle();
  });

  testWidgets('đổi phòng: huỷ thì giữ nội dung, đồng ý thì ghi đè', (
    tester,
  ) async {
    await _openForm(tester, _buildApp(_FakeListingRepo()));
    await _pickRoom(tester, 'P101 - Tầng 1');
    await tester.enterText(_field('fields.listingTitle'), 'Tin A');

    await _pickRoom(tester, 'P102 - Phòng góc');
    await tester.tap(find.text(t('cancel')));
    await tester.pumpAndSettle();
    expect(_textOf(tester, 'fields.listingRoom'), 'P101 - Tầng 1');
    expect(_textOf(tester, 'fields.listingTitle'), 'Tin A');

    await _pickRoom(tester, 'P102 - Phòng góc');
    await tester.tap(find.text(t('listingChangeRoomAction')));
    await tester.pumpAndSettle();
    expect(_textOf(tester, 'fields.listingRoom'), 'P102 - Phòng góc');
    expect(_textOf(tester, 'fields.listingTitle'), 'Phòng trọ P102');
    // Phòng đang có người thuê: nhắc chọn ngày vào.
    expect(
      find.text(t('listingRoomNotVacant', {'status': t('roomStatusOccupied')})),
      findsOneWidget,
    );
  });

  testWidgets('giá tin khác giá phòng → nhắc và dùng lại giá phòng', (
    tester,
  ) async {
    await _openForm(tester, _buildApp(_FakeListingRepo()));
    await _pickRoom(tester, 'P101 - Tầng 1');
    expect(find.text(t('listingUseRoomPrice')), findsNothing);

    await tester.enterText(_field('fields.rentPrice'), '2800000');
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('listingUseRoomPrice')));
    await tester.pumpAndSettle();

    expect(_textOf(tester, 'fields.rentPrice'), '3.000.000');
    expect(find.text(t('listingUseRoomPrice')), findsNothing);
  });

  testWidgets('tải lỗi → Thử lại được (danh sách phòng và dữ liệu phòng)', (
    tester,
  ) async {
    final repo = _FakeListingRepo()..failRooms = true;
    await _openForm(tester, _buildApp(repo));
    expect(find.text(t('listingLoadRoomsError')), findsOneWidget);

    repo
      ..failRooms = false
      ..failSource = true;
    await tester.tap(find.text(t('retry')));
    await tester.pumpAndSettle();
    await _pickRoom(tester, 'P101 - Tầng 1');
    expect(find.text(t('listingLoadRoomSourceError')), findsOneWidget);
    expect(_field('fields.listingRoom'), findsOneWidget);
    expect(_field('fields.listingTitle'), findsNothing);

    repo.failSource = false;
    await tester.tap(find.text(t('retry')));
    await tester.pumpAndSettle();
    expect(_textOf(tester, 'fields.listingTitle'), 'Phòng trọ P101');
  });

  testWidgets(
    'sửa phòng rồi quay lại: diện tích mới, nội dung tin giữ nguyên',
    (tester) async {
      final repo = _FakeListingRepo();
      await _openForm(
        tester,
        _buildApp(
          repo,
          onEditRoom: () => repo.sources['r-P101'] = _sourceJson(
            code: 'P101',
            area: 30,
            rentPrice: 3200000,
          ),
        ),
      );
      await _pickRoom(tester, 'P101 - Tầng 1');
      await tester.enterText(_field('fields.listingTitle'), 'Tin A');

      await tester.tap(find.byTooltip(t('listingEditRoomInfo')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('lưu phòng'));
      await tester.pumpAndSettle();

      expect(find.text('30 m²'), findsOneWidget);
      expect(_textOf(tester, 'fields.listingTitle'), 'Tin A');
      expect(_textOf(tester, 'fields.rentPrice'), '3.000.000');
      expect(find.text(t('listingUseRoomPrice')), findsOneWidget);
    },
  );

  testWidgets('chỉ có quyền listing: tạo được nháp, không thấy nút sửa phòng', (
    tester,
  ) async {
    final repo = _FakeListingRepo();
    await _openForm(
      tester,
      _buildApp(
        repo,
        permissions: const {Perm.listingView, Perm.listingCreate},
      ),
    );
    await _pickRoom(tester, 'P101 - Tầng 1');
    expect(find.byTooltip(t('listingEditRoomInfo')), findsNothing);

    await tester.tap(find.text(t('listingSaveDraft')));
    await tester.pumpAndSettle();
    expect(repo.created, hasLength(1));
  });

  testWidgets('sửa nháp: khoá ô phòng, lưu nháp và đăng được', (tester) async {
    final repo = _FakeListingRepo();
    await _openEdit(tester, repo);

    expect(find.text(t('listingEditTitle')), findsOneWidget);
    expect(_textOf(tester, 'fields.listingRoom'), 'P101 - Tầng 1');
    expect(
      tester.widget<TextFormField>(_field('fields.listingRoom')).enabled,
      isFalse,
    );
    expect(find.text(t('listingSaveDraft')), findsOneWidget);

    await tester.enterText(_field('fields.listingTitle'), 'Tin sửa');
    await tester.enterText(_field('fields.rentPrice'), '2800000');
    await tester.pumpAndSettle();
    expect(find.text(t('listingUseRoomPrice')), findsOneWidget);

    await tester.tap(find.text(t('listingPublish')));
    await tester.pump();
    await tester.pump();
    expect(find.text(t('listingPublished')), findsOneWidget);
    await tester.pumpAndSettle();

    final data = repo.updated.single;
    expect(data.containsKey('roomId'), isFalse);
    expect(data['title'], 'Tin sửa');
    expect(data['status'], 'published');
    expect(repo.created, isEmpty);
    expect(find.byType(ListingFormScreen), findsNothing);
  });

  testWidgets('sửa tin đang đăng: chỉ có Lưu thay đổi, vẫn phải đủ điều kiện', (
    tester,
  ) async {
    final repo = _FakeListingRepo()..detailStatus = ListingStatus.published;
    await _openEdit(tester, repo);
    expect(find.text(t('listingSaveDraft')), findsNothing);
    expect(find.text(t('listingPublish')), findsNothing);

    await tester.enterText(_field('fields.listingTitle'), '');
    await tester.tap(find.text(t('saveChanges')));
    await tester.pumpAndSettle();
    expect(repo.updated, isEmpty);

    await tester.enterText(_field('fields.listingTitle'), 'Tin sửa');
    await tester.tap(find.text(t('saveChanges')));
    // Chờ cảnh báo trước đó trượt ra hết.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(t('listingUpdated')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(repo.updated.single.containsKey('status'), isFalse);
  });

  testWidgets('sửa tin đã ẩn: không cần đủ điều kiện đăng', (tester) async {
    final repo = _FakeListingRepo()..detailStatus = ListingStatus.hidden;
    await _openEdit(tester, repo);
    await tester.enterText(_field('fields.listingTitle'), '');
    await tester.tap(find.text(t('saveChanges')));
    await tester.pumpAndSettle();
    expect(repo.updated.single['title'], isNull);
  });

  testWidgets('phòng có người thuê, ngày vào đã qua: phải chọn ngày mới', (
    tester,
  ) async {
    final repo = _FakeListingRepo()
      ..detailStatus = ListingStatus.published
      ..detailRoomKey = 'r-P102';
    (repo.sources['r-P102']!['detail']
            as Map<String, dynamic>)['availableFrom'] =
        '2020-01-01';
    await _openEdit(tester, repo);

    await tester.tap(find.text(t('saveChanges')));
    await tester.pumpAndSettle();
    expect(repo.updated, isEmpty);
    expect(find.text(t('validateErrors.availableFromPast')), findsOneWidget);

    await tester.tap(_field('fields.listingAvailableFrom'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('saveChanges')));
    await tester.pumpAndSettle();
    expect(repo.updated, hasLength(1));
  });

  testWidgets('không có listing.create: ẩn nút tạo và chặn route', (
    tester,
  ) async {
    await tester.pumpWidget(
      _buildApp(_FakeListingRepo(), permissions: const {Perm.listingView}),
    );
    await tester.pumpAndSettle();
    expect(find.text(t('listingEmptyTitle')), findsOneWidget);
    expect(find.text(t('listingAdd')), findsNothing);

    tester
        .element(find.byType(ListListingScreen))
        .push(AppRoutes.createListing, extra: {'workspaceId': 'ws-1'});
    await tester.pumpAndSettle();
    expect(find.byType(ListingFormScreen), findsNothing);
    expect(find.text('wrapper'), findsOneWidget);
  });
}
