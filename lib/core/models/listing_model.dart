import 'package:roomee/core/models/amenity_model.dart';
import 'package:roomee/core/models/image_model.dart';
import 'package:roomee/core/models/province_model.dart';
import 'package:roomee/core/models/ward_model.dart';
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

  final ListingDetailModel? detail;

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
    this.detail,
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
      detail: json['detail'] == null
          ? null
          : ListingDetailModel.fromJson(json['detail'] as Map<String, dynamic>),
    );
  }
}

class ListingRoomOptionModel {
  final String id;
  final String code;
  final String? name;
  final int? floor;
  final RoomStatus status;

  /// Khác null: phòng đã có tin đăng.
  final String? listingId;

  const ListingRoomOptionModel({
    required this.id,
    required this.code,
    this.name,
    this.floor,
    this.status = RoomStatus.available,
    this.listingId,
  });

  factory ListingRoomOptionModel.fromJson(Map<String, dynamic> json) {
    return ListingRoomOptionModel(
      id: json['id']?.toString() ?? '',
      code: json['code'] as String? ?? '',
      name: json['name'] as String?,
      floor: (json['floor'] as num?)?.toInt(),
      status: RoomStatus.fromValue(json['status'] as String?),
      listingId: json['listingId'] as String?,
    );
  }
}

class ListingRoomSourceModel {
  final ListingRoomModel room;
  final ListingDetailModel detail;

  const ListingRoomSourceModel({required this.room, required this.detail});

  factory ListingRoomSourceModel.fromJson(Map<String, dynamic> json) {
    return ListingRoomSourceModel(
      room: ListingRoomModel.fromJson(json['room'] as Map<String, dynamic>),
      detail: ListingDetailModel.fromJson(
        json['detail'] as Map<String, dynamic>,
      ),
    );
  }
}

class ListingDetailModel {
  final String? title;
  final String? description;
  final int rentPrice;
  final int deposit;
  final DateTime? availableFrom;
  final int? minLeaseMonths;
  final ListingGenderPreference genderPreference;
  final DateTime? pushedAt;
  final List<ImageModel> images;
  final ListingDetailRoomModel room;
  final List<ListingServiceFeeModel> serviceFees;
  final ListingWorkspaceModel workspace;

  const ListingDetailModel({
    this.title,
    this.description,
    this.rentPrice = 0,
    this.deposit = 0,
    this.availableFrom,
    this.minLeaseMonths,
    this.genderPreference = ListingGenderPreference.any,
    this.pushedAt,
    this.images = const [],
    required this.room,
    this.serviceFees = const [],
    required this.workspace,
  });

  factory ListingDetailModel.fromJson(Map<String, dynamic> json) {
    return ListingDetailModel(
      title: json['title'] as String?,
      description: json['description'] as String?,
      rentPrice: (json['rentPrice'] as num?)?.toInt() ?? 0,
      deposit: (json['deposit'] as num?)?.toInt() ?? 0,
      availableFrom: DateTime.tryParse(json['availableFrom'] as String? ?? ''),
      minLeaseMonths: (json['minLeaseMonths'] as num?)?.toInt(),
      genderPreference: ListingGenderPreference.fromValue(
        json['genderPreference'] as String?,
      ),
      pushedAt: DateTime.tryParse(json['pushedAt'] as String? ?? ''),
      images: _parseList(json['images'], ImageModel.fromJson),
      room: ListingDetailRoomModel.fromJson(
        json['room'] as Map<String, dynamic>,
      ),
      serviceFees: _parseList(
        json['serviceFees'],
        ListingServiceFeeModel.fromJson,
      ),
      workspace: ListingWorkspaceModel.fromJson(
        json['workspace'] as Map<String, dynamic>,
      ),
    );
  }
}

class ListingDetailRoomModel {
  final int? floor;
  final double? area;
  final int maxOccupants;
  final List<AmenityModel> amenities;
  final List<String> customAmenities;

  const ListingDetailRoomModel({
    this.floor,
    this.area,
    this.maxOccupants = 1,
    this.amenities = const [],
    this.customAmenities = const [],
  });

  factory ListingDetailRoomModel.fromJson(Map<String, dynamic> json) {
    return ListingDetailRoomModel(
      floor: (json['floor'] as num?)?.toInt(),
      area: (json['area'] as num?)?.toDouble(),
      maxOccupants: (json['maxOccupants'] as num?)?.toInt() ?? 1,
      amenities: _parseList(json['amenities'], AmenityModel.fromJson),
      customAmenities:
          (json['customAmenities'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}

class ListingServiceFeeModel {
  final String name;
  final ServiceFeeChargeType chargeType;
  final String? unit;
  final int price;

  const ListingServiceFeeModel({
    required this.name,
    this.chargeType = ServiceFeeChargeType.perRoom,
    this.unit,
    this.price = 0,
  });

  factory ListingServiceFeeModel.fromJson(Map<String, dynamic> json) {
    return ListingServiceFeeModel(
      name: json['name'] as String? ?? '',
      chargeType: ServiceFeeChargeType.fromValue(json['chargeType'] as String?),
      unit: json['unit'] as String?,
      price: (json['price'] as num?)?.toInt() ?? 0,
    );
  }
}

class ListingWorkspaceModel {
  final String id;
  final String name;
  final WorkspaceType type;
  final String? icon;
  final String? color;
  final String? description;
  final List<ImageModel> images;
  final String address;
  final ProvinceModel? province;
  final WardModel? ward;
  final String contactName;
  final String contactPhone;
  final String? contactZalo;

  const ListingWorkspaceModel({
    required this.id,
    required this.name,
    this.type = WorkspaceType.rentedRoom,
    this.icon,
    this.color,
    this.description,
    this.images = const [],
    this.address = '',
    this.province,
    this.ward,
    this.contactName = '',
    this.contactPhone = '',
    this.contactZalo,
  });

  String get fullAddress => [
    address,
    ward?.fullName ?? '',
    province?.fullName ?? '',
  ].where((part) => part.isNotEmpty).join(', ');

  factory ListingWorkspaceModel.fromJson(Map<String, dynamic> json) {
    return ListingWorkspaceModel(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      type: WorkspaceType.fromValue(json['type'] as String?),
      icon: json['icon'] as String?,
      color: json['color'] as String?,
      description: json['description'] as String?,
      images: _parseList(json['images'], ImageModel.fromJson),
      address: json['address'] as String? ?? '',
      province: json['province'] != null
          ? ProvinceModel.fromJson(json['province'] as Map<String, dynamic>)
          : null,
      ward: json['ward'] != null
          ? WardModel.fromJson(json['ward'] as Map<String, dynamic>)
          : null,
      contactName: json['contactName'] as String? ?? '',
      contactPhone: json['contactPhone'] as String? ?? '',
      contactZalo: json['contactZalo'] as String?,
    );
  }
}

List<T> _parseList<T>(
  dynamic json,
  T Function(Map<String, dynamic>) fromJson,
) =>
    (json as List<dynamic>?)
        ?.map((e) => fromJson(e as Map<String, dynamic>))
        .toList() ??
    const [];
