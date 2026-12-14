import 'package:roomee/utils/constanst.dart';

class AmenityModel {
  final String id;
  final String code;
  final String name;
  final String? nameEn;
  final String? icon;
  final AmenityCategory category;
  final int sortOrder;

  const AmenityModel({
    required this.id,
    required this.code,
    required this.name,
    this.nameEn,
    this.icon,
    this.category = AmenityCategory.inRoom,
    this.sortOrder = 0,
  });

  String localizedName(String languageCode) {
    final en = nameEn?.trim();
    if (languageCode == 'en' && en != null && en.isNotEmpty) return en;
    return name;
  }

  factory AmenityModel.fromJson(Map<String, dynamic> json) {
    return AmenityModel(
      id: json['id']?.toString() ?? '',
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      nameEn: json['nameEn'] as String?,
      icon: json['icon'] as String?,
      category: AmenityCategory.fromValue(json['category'] as String?),
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'name': name,
      if (nameEn != null) 'nameEn': nameEn,
      if (icon != null) 'icon': icon,
      'category': category.value,
      'sortOrder': sortOrder,
    };
  }
}
