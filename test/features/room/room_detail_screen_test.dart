import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/features/room/data/room_repository.dart';
import 'package:roomee/features/room/presentation/bloc/room_bloc.dart';
import 'package:roomee/features/room/presentation/screens/detail_room_screen.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class _FakeRoomRepo implements IRoomRepository {
  @override
  Future<PaginationModel<RoomModel>> getRooms(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return const PaginationModel(
      data: [],
      total: 0,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<RoomModel> getRoomById(String workspaceId, String id) async {
    // Chi tiết phòng trả kèm tiện nghi (API danh sách không có).
    return RoomModel(
      id: id,
      workspaceId: workspaceId,
      code: 'P-101',
      name: 'Phòng test',
      floor: 1,
      area: 20,
      rentPrice: 2500000,
      deposit: 2500000,
      maxOccupants: 2,
      status: RoomStatus.available,
      description: 'Mô tả phòng test',
      amenities: const [
        AmenityModel(id: 'a-1', code: 'wifi', name: 'WiFi miễn phí', icon: 'wifi'),
        AmenityModel(
          id: 'a-2',
          code: 'air_conditioner',
          name: 'Điều hòa',
          icon: 'snowflake',
        ),
      ],
      customAmenities: const ['Máy sấy quần áo'],
    );
  }

  @override
  Future<List<RoomAmenitySourceModel>> getAmenitySourceRooms(
    String workspaceId,
  ) async {
    return const [];
  }

  @override
  Future<RoomModel> createRoom(
    String workspaceId,
    Map<String, dynamic> data,
  ) async {
    throw UnimplementedError();
  }

  @override
  Future<RoomModel> updateRoom(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) async {
    throw UnimplementedError();
  }

  @override
  Future<RoomModel> duplicateRoom(String workspaceId, String id) async {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteRoom(String workspaceId, String id) async {}
}

Widget _buildTestApp(RoomModel room) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<RoomBloc>(
        create: (_) => RoomBloc(repository: _FakeRoomRepo()),
      ),
    ],
    child: MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
      home: DetailRoomScreen(
        workspaceId: 'ws-1',
        room: room,
        roomRepository: _FakeRoomRepo(),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await AppLocalizations.preload();
  });

  testWidgets('renders room detail and formatted values', (tester) async {
    const room = RoomModel(
      id: 'room-1',
      workspaceId: 'ws-1',
      code: 'P-101',
      name: 'Phòng test',
      floor: 1,
      area: 20,
      rentPrice: 2500000,
      deposit: 2500000,
      maxOccupants: 2,
      status: RoomStatus.available,
      description: 'Mô tả phòng test',
    );

    await tester.pumpWidget(_buildTestApp(room));
    await tester.pumpAndSettle();

    expect(find.text(t('detailRoomTitle')), findsOneWidget);
    expect(find.text('P-101'), findsWidgets);
    expect(find.text('Phòng test'), findsWidgets);
    expect(find.text(FunctionHelper.formatCurrency(2500000)), findsWidgets);
    expect(find.text(t('roomStatusAvailable')), findsWidgets);
    expect(find.text('Mô tả phòng test'), findsOneWidget);
    expect(find.text(t('roomFloorValue', {'floor': '1'})), findsOneWidget);
    expect(find.text(t('roomAreaValue', {'area': '20'})), findsOneWidget);
    expect(find.text(t('roomOccupantsValue', {'count': '2'})), findsOneWidget);
    expect(find.text(t('roomAmenitiesTitle')), findsOneWidget);
    expect(find.text('WiFi miễn phí'), findsOneWidget);
    expect(find.text('Điều hòa'), findsOneWidget);
    expect(find.text('Máy sấy quần áo'), findsOneWidget);
  });
}
