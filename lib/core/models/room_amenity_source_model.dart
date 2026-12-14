import 'package:roomee/core/models/image_model.dart';
import 'package:roomee/utils/constanst.dart';

class RoomAmenitySourceModel {
  final String id;
  final String code;
  final String? name;
  final int? floor;
  final RoomStatus status;
  final int amenityCount;
  final List<ImageModel> images;

  const RoomAmenitySourceModel({
    required this.id,
    required this.code,
    this.name,
    this.floor,
    this.status = RoomStatus.available,
    this.amenityCount = 0,
    this.images = const [],
  });

  String get displayName =>
      name != null && name!.trim().isNotEmpty ? name!.trim() : code;

  String? get primaryImageUrl => images.isNotEmpty ? images.first.url : null;

  factory RoomAmenitySourceModel.fromJson(Map<String, dynamic> json) {
    return RoomAmenitySourceModel(
      id: json['id']?.toString() ?? '',
      code: json['code'] as String? ?? '',
      name: json['name'] as String?,
      floor: (json['floor'] as num?)?.toInt(),
      status: RoomStatus.fromValue(json['status'] as String?),
      amenityCount: (json['amenityCount'] as num?)?.toInt() ?? 0,
      images:
          (json['images'] as List<dynamic>?)
              ?.map((e) => ImageModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}
