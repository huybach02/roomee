import 'package:roomee/core/models/models.dart';
import 'package:roomee/utils/constanst.dart';

enum ListingViewMode {
  vertical('vertical'),
  horizontal('horizontal');

  final String value;
  const ListingViewMode(this.value);

  static ListingViewMode fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => vertical);
}

enum HomeListingSort {
  newest('newest'),
  priceAsc('price_asc'),
  priceDesc('price_desc'),
  areaDesc('area_desc');

  final String value;
  const HomeListingSort(this.value);

  static HomeListingSort fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => newest);
}

class HomeListingModel {
  final String id;
  final String? title;
  final int rentPrice;
  final DateTime? availableFrom;
  final ListingGenderPreference genderPreference;
  final DateTime? pushedAt;
  final String? coverImageUrl;
  final int imageCount;
  final double? area;
  final int maxOccupants;
  final int? floor;
  final WorkspaceType workspaceType;
  final ProvinceModel? province;
  final WardModel? ward;

  const HomeListingModel({
    required this.id,
    this.title,
    this.rentPrice = 0,
    this.availableFrom,
    this.genderPreference = ListingGenderPreference.any,
    this.pushedAt,
    this.coverImageUrl,
    this.imageCount = 0,
    this.area,
    this.maxOccupants = 1,
    this.floor,
    this.workspaceType = WorkspaceType.rentedRoom,
    this.province,
    this.ward,
  });

  factory HomeListingModel.fromJson(Map<String, dynamic> json) {
    final room = json['room'] is Map<String, dynamic>
        ? json['room'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final workspace = json['workspace'] is Map<String, dynamic>
        ? json['workspace'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return HomeListingModel(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String?,
      rentPrice: (json['rentPrice'] as num?)?.toInt() ?? 0,
      availableFrom: DateTime.tryParse(json['availableFrom'] as String? ?? ''),
      genderPreference: ListingGenderPreference.fromValue(
        json['genderPreference'] as String?,
      ),
      pushedAt: DateTime.tryParse(json['pushedAt'] as String? ?? ''),
      coverImageUrl: json['coverImageUrl'] as String?,
      imageCount: (json['imageCount'] as num?)?.toInt() ?? 0,
      area: (room['area'] as num?)?.toDouble(),
      maxOccupants: (room['maxOccupants'] as num?)?.toInt() ?? 1,
      floor: (room['floor'] as num?)?.toInt(),
      workspaceType: WorkspaceType.fromValue(workspace['type'] as String?),
      province: workspace['province'] is Map<String, dynamic>
          ? ProvinceModel.fromJson(
              workspace['province'] as Map<String, dynamic>,
            )
          : null,
      ward: workspace['ward'] is Map<String, dynamic>
          ? WardModel.fromJson(workspace['ward'] as Map<String, dynamic>)
          : null,
    );
  }
}
