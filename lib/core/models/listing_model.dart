import 'package:roomee/utils/constanst.dart';

/// Thông tin phòng đi kèm tin đăng trong màn quản lý.
class ListingRoomModel {
  final String id;
  final String code;
  final String? name;
  final RoomStatus status;
  final int rentPrice;
  final int deposit;

  const ListingRoomModel({
    required this.id,
    required this.code,
    this.name,
    this.status = RoomStatus.available,
    this.rentPrice = 0,
    this.deposit = 0,
  });

  factory ListingRoomModel.fromJson(Map<String, dynamic> json) {
    return ListingRoomModel(
      id: json['id']?.toString() ?? '',
      code: json['code'] as String? ?? '',
      name: json['name'] as String?,
      status: RoomStatus.fromValue(json['status'] as String?),
      rentPrice: (json['rentPrice'] as num?)?.toInt() ?? 0,
      deposit: (json['deposit'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Tin đăng trong danh sách quản lý (khớp `ListingItemDto` của backend).
class ListingModel {
  final String id;
  final String workspaceId;
  final ListingRoomModel room;
  final String? title;
  final int rentPrice;
  final DateTime? availableFrom;
  final String? coverImageUrl;
  final ListingStatus status;
  final ListingDisplayState displayState;
  final DateTime? publishedAt;
  final DateTime? pushedAt;
  final DateTime? nextPushAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ListingModel({
    required this.id,
    required this.workspaceId,
    required this.room,
    this.title,
    this.rentPrice = 0,
    this.availableFrom,
    this.coverImageUrl,
    this.status = ListingStatus.draft,
    this.displayState = ListingDisplayState.draft,
    this.publishedAt,
    this.pushedAt,
    this.nextPushAt,
    this.createdAt,
    this.updatedAt,
  });

  factory ListingModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(String key) =>
        DateTime.tryParse(json[key] as String? ?? '');

    return ListingModel(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      room: ListingRoomModel.fromJson(json['room'] as Map<String, dynamic>),
      title: json['title'] as String?,
      rentPrice: (json['rentPrice'] as num?)?.toInt() ?? 0,
      availableFrom: parseDate('availableFrom'),
      coverImageUrl: json['coverImageUrl'] as String?,
      status: ListingStatus.fromValue(json['status'] as String?),
      displayState: ListingDisplayState.fromValue(
        json['displayState'] as String?,
      ),
      publishedAt: parseDate('publishedAt'),
      pushedAt: parseDate('pushedAt'),
      nextPushAt: parseDate('nextPushAt'),
      createdAt: parseDate('createdAt'),
      updatedAt: parseDate('updatedAt'),
    );
  }
}
