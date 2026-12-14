import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/amenity/data/amenity_repository.dart';
import 'package:roomee/features/amenity/presentation/widgets/room_amenity_section.dart';
import 'package:roomee/features/room/data/room_repository.dart';
import 'package:roomee/utils/constanst.dart';

class _FakeAmenityRepo implements IAmenityRepository {
  @override
  Future<List<AmenityModel>> getAmenities() async {
    return const [
      AmenityModel(
        id: 'a-1',
        code: 'wifi',
        name: 'WiFi miễn phí',
        nameEn: 'Free Wi-Fi',
        icon: 'wifi',
        category: AmenityCategory.inRoom,
        sortOrder: 1,
      ),
      AmenityModel(
        id: 'a-2',
        code: 'elevator',
        name: 'Thang máy',
        nameEn: 'Elevator',
        icon: 'elevator',
        category: AmenityCategory.building,
        sortOrder: 15,
      ),
    ];
  }
}

class _FakeRoomRepo implements IRoomRepository {
  @override
  Future<List<RoomAmenitySourceModel>> getAmenitySourceRooms(
    String workspaceId,
  ) async {
    return const [];
  }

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
    throw UnimplementedError();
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

/// Harness giữ state như form phòng thật (danh sách tiện nghi + tiện nghi khác).
class _SectionHarness extends StatefulWidget {
  const _SectionHarness();

  @override
  State<_SectionHarness> createState() => _SectionHarnessState();
}

class _SectionHarnessState extends State<_SectionHarness> {
  List<AmenityModel> amenities = const [];
  List<String> customAmenities = const [];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: RoomAmenitySection(
          workspaceId: 'ws-1',
          amenities: amenities,
          customAmenities: customAmenities,
          amenityRepository: _FakeAmenityRepo(),
          roomRepository: _FakeRoomRepo(),
          onAmenitiesChanged: (value) => setState(() => amenities = value),
          onCustomAmenitiesChanged: (value) =>
              setState(() => customAmenities = value),
        ),
      ),
    );
  }
}

Widget _buildTestApp() {
  return MaterialApp(
    locale: const Locale('vi'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('vi'), Locale('en')],
    home: const _SectionHarness(),
  );
}

Future<void> _openPickerSheet(WidgetTester tester) async {
  await tester.tap(find.text(t('roomAmenityPickButton')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await AppLocalizations.preload();
  });

  testWidgets('renders buttons and empty state', (tester) async {
    await tester.pumpWidget(_buildTestApp());
    await tester.pumpAndSettle();

    expect(find.text(t('roomAmenitiesTitle')), findsOneWidget);
    expect(find.text(t('roomAmenityPickButton')), findsOneWidget);
    expect(find.text(t('roomAmenityCopyButton')), findsOneWidget);
    expect(find.text(t('roomAmenityEmpty')), findsOneWidget);
  });

  testWidgets('picks available amenities from popup', (tester) async {
    await tester.pumpWidget(_buildTestApp());
    await tester.pumpAndSettle();

    await _openPickerSheet(tester);

    expect(find.text(t('roomAmenityPickerTitle')), findsOneWidget);
    expect(find.text(t('amenityCategoryInRoom')), findsOneWidget);
    expect(find.text(t('amenityCategoryBuilding')), findsOneWidget);

    // Tick 2 tiện nghi rồi áp dụng.
    await tester.tap(find.text('WiFi miễn phí'));
    await tester.pump();
    await tester.tap(find.text('Thang máy'));
    await tester.pump();
    expect(
      find.text(t('roomAmenityCount', {'count': '2'})),
      findsWidgets,
    );

    await tester.tap(find.text(t('roomAmenityApply')));
    await tester.pumpAndSettle();

    expect(find.text(t('roomAmenityEmpty')), findsNothing);
    expect(find.text('WiFi miễn phí'), findsOneWidget);
    expect(find.text('Thang máy'), findsOneWidget);
  });

  testWidgets('adds custom amenity and rejects duplicate', (tester) async {
    await tester.pumpWidget(_buildTestApp());
    await tester.pumpAndSettle();

    final input = find.byType(AppTextField);
    await tester.enterText(input, 'Máy sấy quần áo');
    await tester.pump();
    await tester.tap(find.text(t('roomAmenityCustomAdd')));
    await tester.pumpAndSettle();

    expect(find.text('Máy sấy quần áo'), findsOneWidget);

    // Nhập trùng (khác hoa/thường) → cảnh báo, không thêm chip thứ 2.
    await tester.enterText(input, 'MÁY SẤY QUẦN ÁO');
    await tester.pump();
    await tester.tap(find.text(t('roomAmenityCustomAdd')));
    await tester.pumpAndSettle();

    expect(find.text('Máy sấy quần áo'), findsOneWidget);
    expect(find.text(t('roomAmenityCustomDuplicate')), findsOneWidget);
  });

  testWidgets('limits custom amenities', (tester) async {
    await tester.pumpWidget(_buildTestApp());
    await tester.pumpAndSettle();

    final input = find.byType(AppTextField);

    for (var i = 0; i < ValidationConfig.amenityCustomMax; i++) {
      await tester.enterText(input, 'Tiện nghi $i');
      await tester.pump();
      await tester.tap(find.text(t('roomAmenityCustomAdd')));
      await tester.pumpAndSettle();
    }

    await tester.enterText(input, 'Tiện nghi vượt giới hạn');
    await tester.pump();
    await tester.tap(find.text(t('roomAmenityCustomAdd')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        t('roomAmenityCustomMax', {'max': '${ValidationConfig.amenityCustomMax}'}),
      ),
      findsOneWidget,
    );
    expect(
      find.byType(AppBadge),
      findsNWidgets(ValidationConfig.amenityCustomMax),
    );
  });
}
