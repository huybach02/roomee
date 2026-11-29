import 'package:roomee/core/models/image_model.dart';
import 'package:roomee/core/models/province_model.dart';
import 'package:roomee/core/models/ward_model.dart';
import 'package:roomee/utils/constanst.dart';

class WorkspaceModel {
  final String id;
  final String userId;
  final WorkspaceType type;
  final String name;
  final String code;
  final String? icon;
  final String? color;
  final double area;
  final int numberOfRooms;
  final int provinceId;
  final ProvinceModel? province;
  final int wardId;
  final WardModel? ward;
  final String address;
  final String? description;
  final String contactName;
  final String contactPhone;
  final String? contactZalo;
  final int status;
  final List<ImageModel> images;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? createdBy;
  final String? updatedBy;
  final DateTime? deletedAt;
  final String? deletedBy;

  const WorkspaceModel({
    required this.id,
    required this.userId,
    this.type = WorkspaceType.rentedRoom,
    required this.name,
    this.code = '',
    this.icon,
    this.color,
    required this.area,
    this.numberOfRooms = 0,
    required this.provinceId,
    this.province,
    required this.wardId,
    this.ward,
    required this.address,
    this.description,
    required this.contactName,
    required this.contactPhone,
    this.contactZalo,
    this.status = 1,
    this.images = const [],
    this.createdAt,
    this.updatedAt,
    this.createdBy,
    this.updatedBy,
    this.deletedAt,
    this.deletedBy,
  });

  bool get isActive => status == 1;

  String? get primaryImageUrl => images.isNotEmpty ? images.first.url : null;

  factory WorkspaceModel.fromJson(Map<String, dynamic> json) {
    return WorkspaceModel(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      type: WorkspaceType.fromValue(json['type'] as String?),
      name: json['name'] as String? ?? '',
      code: json['code'] as String? ?? '',
      icon: json['icon'] as String?,
      color: json['color'] as String?,
      area: (json['area'] as num?)?.toDouble() ?? 0.0,
      numberOfRooms: (json['numberOfRooms'] as num?)?.toInt() ?? 0,
      provinceId: (json['provinceId'] as num).toInt(),
      province: json['province'] != null
          ? ProvinceModel.fromJson(json['province'] as Map<String, dynamic>)
          : null,
      wardId: (json['wardId'] as num).toInt(),
      ward: json['ward'] != null
          ? WardModel.fromJson(json['ward'] as Map<String, dynamic>)
          : null,
      address: json['address'] as String? ?? '',
      description: json['description'] as String?,
      contactName: json['contactName'] as String? ?? '',
      contactPhone: json['contactPhone'] as String? ?? '',
      contactZalo: json['contactZalo'] as String?,
      status: (json['status'] as num?)?.toInt() ?? 1,
      images: (json['images'] as List<dynamic>?)
              ?.map((e) => ImageModel.fromJson(e as Map<String, dynamic>))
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
      'userId': userId,
      'type': type.value,
      'name': name,
      'code': code,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      'area': area,
      'numberOfRooms': numberOfRooms,
      'provinceId': provinceId,
      if (province != null) 'province': province!.toJson(),
      'wardId': wardId,
      if (ward != null) 'ward': ward!.toJson(),
      'address': address,
      if (description != null) 'description': description,
      'contactName': contactName,
      'contactPhone': contactPhone,
      if (contactZalo != null) 'contactZalo': contactZalo,
      'status': status,
      if (images.isNotEmpty)
        'images': images.map((img) => img.toJson()).toList(),
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      if (createdBy != null) 'createdBy': createdBy,
      if (updatedBy != null) 'updatedBy': updatedBy,
      if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      if (deletedBy != null) 'deletedBy': deletedBy,
    };
  }

  WorkspaceModel copyWith({
    String? id,
    String? userId,
    WorkspaceType? type,
    String? name,
    String? code,
    String? icon,
    String? color,
    double? area,
    int? numberOfRooms,
    int? provinceId,
    ProvinceModel? province,
    int? wardId,
    WardModel? ward,
    String? address,
    String? description,
    String? contactName,
    String? contactPhone,
    String? contactZalo,
    int? status,
    List<ImageModel>? images,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? updatedBy,
    DateTime? deletedAt,
    String? deletedBy,
  }) {
    return WorkspaceModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      name: name ?? this.name,
      code: code ?? this.code,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      area: area ?? this.area,
      numberOfRooms: numberOfRooms ?? this.numberOfRooms,
      provinceId: provinceId ?? this.provinceId,
      province: province ?? this.province,
      wardId: wardId ?? this.wardId,
      ward: ward ?? this.ward,
      address: address ?? this.address,
      description: description ?? this.description,
      contactName: contactName ?? this.contactName,
      contactPhone: contactPhone ?? this.contactPhone,
      contactZalo: contactZalo ?? this.contactZalo,
      status: status ?? this.status,
      images: images ?? this.images,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
      deletedAt: deletedAt ?? this.deletedAt,
      deletedBy: deletedBy ?? this.deletedBy,
    );
  }
}
