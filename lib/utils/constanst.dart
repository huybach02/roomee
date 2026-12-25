import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:roomee/core/types/types.dart';

export 'package:roomee/core/types/types.dart';

const int _apiPort = 5000;
const int defaultPageSize = 20;
const int maxPageLimit = 100;
const int chatMessagesPageSize = 30;

/// Số tin mỗi lần tải khi tìm tin cũ, bằng giới hạn của server.
const int chatFindPageSize = 100;

/// Các reaction của tin nhắn, khớp với danh sách server cho phép.
const List<String> chatReactions = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

/// Hạn thu hồi tin nhắn, khớp với server.
const Duration chatRecallWindow = Duration(minutes: 15);

/// App báo "đang nhập" lên server tối đa một lần trong khoảng này.
const Duration chatTypingInterval = Duration(seconds: 3);

/// Không có tín hiệu mới trong khoảng này thì coi như đã ngừng nhập.
const Duration chatTypingTimeout = Duration(seconds: 6);

/// Số ảnh tối đa trong một tin nhắn.
const int chatImagesMax = 10;
const int maxServiceFeesPerWorkspace = 50;

String _resolveApiBaseUrl() {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:$_apiPort/api/v1';
  }
  return 'http://localhost:$_apiPort/api/v1';
}

final String apiBaseUrl = _resolveApiBaseUrl();

const String appVersion = '1.0.0';
final String logoAssetPath = 'assets/images/logo.png';

enum UserRole { staff, landlord, tenant, admin }

enum Gender { male, female, other }

enum WorkspaceType {
  rentedRoom('rented_room'),
  apartmentMiniHouse('apartment/mini_house'),
  dormitory('dormitory');

  final String value;
  const WorkspaceType(this.value);

  String get defaultIconKey => switch (this) {
    WorkspaceType.apartmentMiniHouse => 'apartment',
    WorkspaceType.dormitory => 'hotel',
    WorkspaceType.rentedRoom => 'meeting_room',
  };

  IconData get defaultIcon => switch (this) {
    WorkspaceType.apartmentMiniHouse => Icons.apartment_outlined,
    WorkspaceType.dormitory => Icons.hotel_outlined,
    WorkspaceType.rentedRoom => Icons.meeting_room_outlined,
  };

  static WorkspaceType fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => rentedRoom);
}

enum RoomStatus {
  available('available'),
  occupied('occupied'),
  maintenance('maintenance'),
  inactive('inactive');

  final String value;
  const RoomStatus(this.value);

  String get labelKey => switch (this) {
    RoomStatus.available => 'roomStatusAvailable',
    RoomStatus.occupied => 'roomStatusOccupied',
    RoomStatus.maintenance => 'roomStatusMaintenance',
    RoomStatus.inactive => 'roomStatusInactive',
  };

  static RoomStatus fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => available);
}

/// Kiểu tính tiền của phí dịch vụ (khớp enum `ServiceFeeChargeType` của backend).
enum ServiceFeeChargeType {
  byMeter('by_meter'),
  byQuantity('by_quantity'),
  perPerson('per_person'),
  perRoom('per_room');

  final String value;
  const ServiceFeeChargeType(this.value);

  String get labelKey => switch (this) {
    ServiceFeeChargeType.byMeter => 'serviceFee.chargeType.byMeter',
    ServiceFeeChargeType.byQuantity => 'serviceFee.chargeType.byQuantity',
    ServiceFeeChargeType.perPerson => 'serviceFee.chargeType.perPerson',
    ServiceFeeChargeType.perRoom => 'serviceFee.chargeType.perRoom',
  };

  /// Khớp `serviceFeeRequiresUnit()` bên backend: chỉ 2 kiểu đầu cần đơn vị.
  bool get requiresUnit =>
      this == ServiceFeeChargeType.byMeter ||
      this == ServiceFeeChargeType.byQuantity;

  static ServiceFeeChargeType fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => perRoom);
}

enum ListingStatus {
  draft('draft'),
  published('published'),
  hidden('hidden');

  final String value;
  const ListingStatus(this.value);

  String get labelKey => switch (this) {
    ListingStatus.draft => 'listingStatusDraft',
    ListingStatus.published => 'listingStatusPublished',
    ListingStatus.hidden => 'listingStatusHidden',
  };

  static ListingStatus fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => draft);
}

enum ListingGenderPreference {
  any('any'),
  male('male'),
  female('female');

  final String value;
  const ListingGenderPreference(this.value);

  String get labelKey => switch (this) {
    ListingGenderPreference.any => 'listingGenderAny',
    ListingGenderPreference.male => 'genderMale',
    ListingGenderPreference.female => 'genderFemale',
  };

  static ListingGenderPreference fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => any);
}

enum ListingDisplayState {
  visible('visible'),
  draft('draft'),
  hidden('hidden'),
  roomUnavailable('room_unavailable'),
  roomInactive('room_inactive'),
  workspaceInactive('workspace_inactive');

  final String value;
  const ListingDisplayState(this.value);

  static ListingDisplayState fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => draft);
}

enum AmenityCategory {
  inRoom('in_room'),
  building('building'),
  surrounding('surrounding');

  final String value;
  const AmenityCategory(this.value);

  String get labelKey => switch (this) {
    AmenityCategory.inRoom => 'amenityCategoryInRoom',
    AmenityCategory.building => 'amenityCategoryBuilding',
    AmenityCategory.surrounding => 'amenityCategorySurrounding',
  };

  static AmenityCategory fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => inRoom);
}

enum StaffEmploymentStatus {
  probation('probation'),
  active('active'),
  onLeave('on_leave');

  final String value;
  const StaffEmploymentStatus(this.value);

  String get labelKey => switch (this) {
    StaffEmploymentStatus.probation => 'staffStatusProbation',
    StaffEmploymentStatus.active => 'staffStatusActive',
    StaffEmploymentStatus.onLeave => 'staffStatusOnLeave',
  };

  static StaffEmploymentStatus fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => active);
}

/// Danh sách các item trong Bottom Bar của Chủ trọ / Quản lý trọ
const List<AppNavItem> landlordNavItems = [
  AppNavItem(
    labelKey: 'navHome',
    icon: Icons.home_outlined,
    activeIcon: Icons.home,
  ),
  AppNavItem(
    labelKey: 'navWorkspace',
    icon: Icons.business_outlined,
    activeIcon: Icons.business,
  ),
  AppNavItem(
    labelKey: 'navManageRentals',
    icon: Icons.apartment_outlined,
    activeIcon: Icons.apartment,
  ),
  AppNavItem(
    labelKey: 'navMessages',
    icon: Icons.chat_bubble_outline,
    activeIcon: Icons.chat_bubble,
  ),
  AppNavItem(
    labelKey: 'navMenu',
    icon: Icons.menu,
    activeIcon: Icons.menu_open,
  ),
];

/// Danh sách các item trong Bottom Bar của Người thuê CHƯA có hợp đồng (HomeScreen)
const List<AppNavItem> guestTenantNavItems = [
  AppNavItem(
    labelKey: 'navHome',
    icon: Icons.home_outlined,
    activeIcon: Icons.home,
  ),
  AppNavItem(
    labelKey: 'navMessages',
    icon: Icons.chat_bubble_outline,
    activeIcon: Icons.chat_bubble,
  ),
  AppNavItem(
    labelKey: 'navMenu',
    icon: Icons.menu,
    activeIcon: Icons.menu_open,
  ),
];

/// Danh sách các item trong Bottom Bar của Người thuê trọ
const List<AppNavItem> tenantNavItems = [
  AppNavItem(
    labelKey: 'navHome',
    icon: Icons.home_outlined,
    activeIcon: Icons.home,
  ),
  AppNavItem(
    labelKey: 'navMyRental',
    icon: Icons.meeting_room_outlined,
    activeIcon: Icons.meeting_room,
  ),
  AppNavItem(
    labelKey: 'navMessages',
    icon: Icons.chat_bubble_outline,
    activeIcon: Icons.chat_bubble,
  ),
  AppNavItem(
    labelKey: 'navMenu',
    icon: Icons.menu,
    activeIcon: Icons.menu_open,
  ),
];
