import 'package:roomee/core/models/amenity_model.dart';
import 'package:roomee/core/models/image_model.dart';
import 'package:roomee/utils/constanst.dart';

class RoomModel {
  final String id;
  final String workspaceId;
  final String code;
  final String? name;
  final int? floor;
  final double? area;
  final int rentPrice;
  final int deposit;
  final int maxOccupants;
  final RoomStatus status;
  final String? description;
  final List<ImageModel> images;

  final List<AmenityModel> amenities;

  final List<String> customAmenities;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? createdBy;
  final String? updatedBy;
  final DateTime? deletedAt;
  final String? deletedBy;

  const RoomModel({
    required this.id,
    required this.workspaceId,
    required this.code,
    this.name,
    this.floor,
    this.area,
    this.rentPrice = 0,
    this.deposit = 0,
    this.maxOccupants = 1,
    this.status = RoomStatus.available,
    this.description,
    this.images = const [],
    this.amenities = const [],
    this.customAmenities = const [],
    this.createdAt,
    this.updatedAt,
    this.createdBy,
    this.updatedBy,
    this.deletedAt,
    this.deletedBy,
  });

  String get displayName =>
      name != null && name!.trim().isNotEmpty ? name!.trim() : code;

  String? get primaryImageUrl => images.isNotEmpty ? images.first.url : null;

  factory RoomModel.fromJson(Map<String, dynamic> json) {
    return RoomModel(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      code: json['code'] as String? ?? '',
      name: json['name'] as String?,
      floor: (json['floor'] as num?)?.toInt(),
      area: (json['area'] as num?)?.toDouble(),
      rentPrice: (json['rentPrice'] as num?)?.toInt() ?? 0,
      deposit: (json['deposit'] as num?)?.toInt() ?? 0,
      maxOccupants: (json['maxOccupants'] as num?)?.toInt() ?? 1,
      status: RoomStatus.fromValue(json['status'] as String?),
      description: json['description'] as String?,
      images:
          (json['images'] as List<dynamic>?)
              ?.map((e) => ImageModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      amenities:
          (json['amenities'] as List<dynamic>?)
              ?.map((e) => AmenityModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      customAmenities:
          (json['customAmenities'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
      createdBy: json['createdBy']?.toString(),
      updatedBy: json['updatedBy']?.toString(),
      deletedAt: json['deletedAt'] != null
          ? DateTime.tryParse(json['deletedAt'] as String)
          : null,
      deletedBy: json['deletedBy']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'code': code,
      if (name != null) 'name': name,
      if (floor != null) 'floor': floor,
      if (area != null) 'area': area,
      'rentPrice': rentPrice,
      'deposit': deposit,
      'maxOccupants': maxOccupants,
      'status': status.value,
      if (description != null) 'description': description,
      if (images.isNotEmpty)
        'images': images.map((img) => img.toJson()).toList(),
      if (amenities.isNotEmpty)
        'amenityIds': amenities.map((amenity) => amenity.id).toList(),
      if (customAmenities.isNotEmpty) 'customAmenities': customAmenities,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      if (createdBy != null) 'createdBy': createdBy,
      if (updatedBy != null) 'updatedBy': updatedBy,
      if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      if (deletedBy != null) 'deletedBy': deletedBy,
    };
  }

  RoomModel copyWith({
    String? id,
    String? workspaceId,
    String? code,
    String? name,
    int? floor,
    double? area,
    int? rentPrice,
    int? deposit,
    int? maxOccupants,
    RoomStatus? status,
    String? description,
    List<ImageModel>? images,
    List<AmenityModel>? amenities,
    List<String>? customAmenities,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? updatedBy,
    DateTime? deletedAt,
    String? deletedBy,
  }) {
    return RoomModel(
      id: id ?? this.id,
      workspaceId: workspaceId ?? this.workspaceId,
      code: code ?? this.code,
      name: name ?? this.name,
      floor: floor ?? this.floor,
      area: area ?? this.area,
      rentPrice: rentPrice ?? this.rentPrice,
      deposit: deposit ?? this.deposit,
      maxOccupants: maxOccupants ?? this.maxOccupants,
      status: status ?? this.status,
      description: description ?? this.description,
      images: images ?? this.images,
      amenities: amenities ?? this.amenities,
      customAmenities: customAmenities ?? this.customAmenities,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
      deletedAt: deletedAt ?? this.deletedAt,
      deletedBy: deletedBy ?? this.deletedBy,
    );
  }
}
