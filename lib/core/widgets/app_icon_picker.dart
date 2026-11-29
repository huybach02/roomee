import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/utils/function_helper.dart';

class AppIconCategory {
  final String id;
  final String label;

  const AppIconCategory({required this.id, required this.label});
}

class AppIconOption {
  final String key;
  final IconData icon;
  final String categoryId;
  final String keywords;

  const AppIconOption({
    required this.key,
    required this.icon,
    required this.categoryId,
    this.keywords = '',
  });
}

/// Danh mục icon chuẩn hóa dùng chung cho nhiều tính năng (Workspace, Phòng, Dịch vụ...).
class AppIconCatalog {
  AppIconCatalog._();

  static const String categoryAll = 'all';
  static const String categoryBuilding = 'building';
  static const String categoryRoom = 'room';
  static const String categoryNature = 'nature';
  static const String categorySymbol = 'symbol';
  static const String categoryLifestyle = 'lifestyle';
  static const String categoryTravel = 'travel';

  static List<AppIconCategory> defaultCategories() => [
        AppIconCategory(id: categoryAll, label: t('iconCatAll')),
        AppIconCategory(id: categoryBuilding, label: t('iconCatBuilding')),
        AppIconCategory(id: categoryRoom, label: t('iconCatRoom')),
        AppIconCategory(id: categoryNature, label: t('iconCatNature')),
        AppIconCategory(id: categorySymbol, label: t('iconCatSymbol')),
        AppIconCategory(id: categoryLifestyle, label: t('iconCatLifestyle')),
        AppIconCategory(id: categoryTravel, label: t('iconCatTravel')),
      ];

  static const List<AppIconOption> icons = [
    // Nhà ở & Kiến trúc
    AppIconOption(
      key: 'apartment',
      icon: Icons.apartment_outlined,
      categoryId: categoryBuilding,
      keywords: 'apartment chung cu toa nha building',
    ),
    AppIconOption(
      key: 'home',
      icon: Icons.home_outlined,
      categoryId: categoryBuilding,
      keywords: 'home nha tro house',
    ),
    AppIconOption(
      key: 'house',
      icon: Icons.house_outlined,
      categoryId: categoryBuilding,
      keywords: 'house nha o rieng',
    ),
    AppIconOption(
      key: 'domain',
      icon: Icons.domain_outlined,
      categoryId: categoryBuilding,
      keywords: 'domain toa nha van phong cao oc',
    ),
    AppIconOption(
      key: 'business',
      icon: Icons.business_outlined,
      categoryId: categoryBuilding,
      keywords: 'business cong ty toa nha workspace',
    ),
    AppIconOption(
      key: 'villa',
      icon: Icons.villa_outlined,
      categoryId: categoryBuilding,
      keywords: 'villa biet thu nha vuon',
    ),
    AppIconOption(
      key: 'cottage',
      icon: Icons.cottage_outlined,
      categoryId: categoryBuilding,
      keywords: 'cottage nha go homestay',
    ),
    AppIconOption(
      key: 'holiday_village',
      icon: Icons.holiday_village_outlined,
      categoryId: categoryBuilding,
      keywords: 'holiday village khu tro day nha',
    ),
    AppIconOption(
      key: 'cabin',
      icon: Icons.cabin_outlined,
      categoryId: categoryBuilding,
      keywords: 'cabin nha nho nghi duong',
    ),
    AppIconOption(
      key: 'bungalow',
      icon: Icons.bungalow_outlined,
      categoryId: categoryBuilding,
      keywords: 'bungalow nha tret',
    ),
    AppIconOption(
      key: 'chalet',
      icon: Icons.chalet_outlined,
      categoryId: categoryBuilding,
      keywords: 'chalet nha mai doc',
    ),
    AppIconOption(
      key: 'meeting_room',
      icon: Icons.meeting_room_outlined,
      categoryId: categoryBuilding,
      keywords: 'meeting room phong tro cua',
    ),
    AppIconOption(
      key: 'hotel',
      icon: Icons.hotel_outlined,
      categoryId: categoryBuilding,
      keywords: 'hotel khach san ky tuc xa sleepbox',
    ),
    AppIconOption(
      key: 'storefront',
      icon: Icons.storefront_outlined,
      categoryId: categoryBuilding,
      keywords: 'storefront mat bang cua hang shophouse',
    ),

    // Phòng & Tiện nghi
    AppIconOption(
      key: 'bed',
      icon: Icons.bed_outlined,
      categoryId: categoryRoom,
      keywords: 'bed giuong ngu phong ngu',
    ),
    AppIconOption(
      key: 'king_bed',
      icon: Icons.king_bed_outlined,
      categoryId: categoryRoom,
      keywords: 'king bed giuong doi cao cap',
    ),
    AppIconOption(
      key: 'weekend',
      icon: Icons.weekend_outlined,
      categoryId: categoryRoom,
      keywords: 'weekend sofa phong khach',
    ),
    AppIconOption(
      key: 'chair',
      icon: Icons.chair_outlined,
      categoryId: categoryRoom,
      keywords: 'chair ghe noi that',
    ),
    AppIconOption(
      key: 'kitchen',
      icon: Icons.kitchen_outlined,
      categoryId: categoryRoom,
      keywords: 'kitchen bep tu lanh',
    ),
    AppIconOption(
      key: 'bathtub',
      icon: Icons.bathtub_outlined,
      categoryId: categoryRoom,
      keywords: 'bathtub phong tam ve sinh',
    ),
    AppIconOption(
      key: 'door',
      icon: Icons.door_front_door_outlined,
      categoryId: categoryRoom,
      keywords: 'door cua phong',
    ),
    AppIconOption(
      key: 'balcony',
      icon: Icons.balcony_outlined,
      categoryId: categoryRoom,
      keywords: 'balcony ban cong',
    ),
    AppIconOption(
      key: 'deck',
      icon: Icons.deck_outlined,
      categoryId: categoryRoom,
      keywords: 'deck san thuong ngoai troi',
    ),
    AppIconOption(
      key: 'garage',
      icon: Icons.garage_outlined,
      categoryId: categoryRoom,
      keywords: 'garage nha xe ham xe',
    ),
    AppIconOption(
      key: 'elevator',
      icon: Icons.elevator_outlined,
      categoryId: categoryRoom,
      keywords: 'elevator thang may',
    ),
    AppIconOption(
      key: 'roofing',
      icon: Icons.roofing_outlined,
      categoryId: categoryRoom,
      keywords: 'roofing mai nha',
    ),

    // Thiên nhiên & Môi trường
    AppIconOption(
      key: 'eco',
      icon: Icons.eco_outlined,
      categoryId: categoryNature,
      keywords: 'eco la cay xanh eco friendly',
    ),
    AppIconOption(
      key: 'park',
      icon: Icons.park_outlined,
      categoryId: categoryNature,
      keywords: 'park cong vien cay xanh',
    ),
    AppIconOption(
      key: 'forest',
      icon: Icons.forest_outlined,
      categoryId: categoryNature,
      keywords: 'forest rung cay',
    ),
    AppIconOption(
      key: 'florist',
      icon: Icons.local_florist_outlined,
      categoryId: categoryNature,
      keywords: 'florist hoa flower vuon',
    ),
    AppIconOption(
      key: 'spa',
      icon: Icons.spa_outlined,
      categoryId: categoryNature,
      keywords: 'spa thu gian sen',
    ),
    AppIconOption(
      key: 'sunny',
      icon: Icons.wb_sunny_outlined,
      categoryId: categoryNature,
      keywords: 'sunny mat troi nang sunshine',
    ),
    AppIconOption(
      key: 'moon',
      icon: Icons.nights_stay_outlined,
      categoryId: categoryNature,
      keywords: 'moon mat trang dem yen tinh',
    ),
    AppIconOption(
      key: 'water',
      icon: Icons.water_drop_outlined,
      categoryId: categoryNature,
      keywords: 'water giot nuoc',
    ),
    AppIconOption(
      key: 'waves',
      icon: Icons.waves_outlined,
      categoryId: categoryNature,
      keywords: 'waves song bien ho riverside',
    ),
    AppIconOption(
      key: 'terrain',
      icon: Icons.terrain_outlined,
      categoryId: categoryNature,
      keywords: 'terrain nui doi',
    ),
    AppIconOption(
      key: 'landscape',
      icon: Icons.landscape_outlined,
      categoryId: categoryNature,
      keywords: 'landscape phong canh',
    ),
    AppIconOption(
      key: 'pets',
      icon: Icons.pets_outlined,
      categoryId: categoryNature,
      keywords: 'pets thu cung pet friendly',
    ),
    AppIconOption(
      key: 'snowflake',
      icon: Icons.ac_unit_outlined,
      categoryId: categoryNature,
      keywords: 'snowflake tuyet may lanh mat me',
    ),
    AppIconOption(
      key: 'grass',
      icon: Icons.grass_outlined,
      categoryId: categoryNature,
      keywords: 'grass co xanh san vuon',
    ),

    // Biểu tượng & Huy hiệu
    AppIconOption(
      key: 'star',
      icon: Icons.star_outline_rounded,
      categoryId: categorySymbol,
      keywords: 'star ngoi sao noi bat',
    ),
    AppIconOption(
      key: 'favorite',
      icon: Icons.favorite_border_rounded,
      categoryId: categorySymbol,
      keywords: 'favorite trai tim yeu thich',
    ),
    AppIconOption(
      key: 'diamond',
      icon: Icons.diamond_outlined,
      categoryId: categorySymbol,
      keywords: 'diamond kim cuong luxury',
    ),
    AppIconOption(
      key: 'verified',
      icon: Icons.verified_outlined,
      categoryId: categorySymbol,
      keywords: 'verified xac minh uy tin',
    ),
    AppIconOption(
      key: 'premium',
      icon: Icons.workspace_premium_outlined,
      categoryId: categorySymbol,
      keywords: 'premium huy chuong vip',
    ),
    AppIconOption(
      key: 'trophy',
      icon: Icons.emoji_events_outlined,
      categoryId: categorySymbol,
      keywords: 'trophy cup giai thuong top',
    ),
    AppIconOption(
      key: 'medal',
      icon: Icons.military_tech_outlined,
      categoryId: categorySymbol,
      keywords: 'medal huy hieu',
    ),
    AppIconOption(
      key: 'bolt',
      icon: Icons.bolt_outlined,
      categoryId: categorySymbol,
      keywords: 'bolt set nang luong dien',
    ),
    AppIconOption(
      key: 'fire',
      icon: Icons.local_fire_department_outlined,
      categoryId: categorySymbol,
      keywords: 'fire lua hot noi bat',
    ),
    AppIconOption(
      key: 'sparkle',
      icon: Icons.auto_awesome_outlined,
      categoryId: categorySymbol,
      keywords: 'sparkle lap lanh moi',
    ),
    AppIconOption(
      key: 'flag',
      icon: Icons.flag_outlined,
      categoryId: categorySymbol,
      keywords: 'flag la co diem moc',
    ),
    AppIconOption(
      key: 'bookmark',
      icon: Icons.bookmark_border_rounded,
      categoryId: categorySymbol,
      keywords: 'bookmark danh dau',
    ),
    AppIconOption(
      key: 'shield',
      icon: Icons.shield_outlined,
      categoryId: categorySymbol,
      keywords: 'shield bao ve an ninh',
    ),
    AppIconOption(
      key: 'rocket',
      icon: Icons.rocket_launch_outlined,
      categoryId: categorySymbol,
      keywords: 'rocket ten lua genz khoi nghiep',
    ),

    // Đời sống & Công việc
    AppIconOption(
      key: 'cafe',
      icon: Icons.local_cafe_outlined,
      categoryId: categoryLifestyle,
      keywords: 'cafe ca phe chill',
    ),
    AppIconOption(
      key: 'restaurant',
      icon: Icons.restaurant_outlined,
      categoryId: categoryLifestyle,
      keywords: 'restaurant an uong nha hang',
    ),
    AppIconOption(
      key: 'shopping',
      icon: Icons.shopping_bag_outlined,
      categoryId: categoryLifestyle,
      keywords: 'shopping mua sam tien ich',
    ),
    AppIconOption(
      key: 'fitness',
      icon: Icons.fitness_center_outlined,
      categoryId: categoryLifestyle,
      keywords: 'fitness gym the thao',
    ),
    AppIconOption(
      key: 'gaming',
      icon: Icons.sports_esports_outlined,
      categoryId: categoryLifestyle,
      keywords: 'gaming game giai tri',
    ),
    AppIconOption(
      key: 'music',
      icon: Icons.music_note_outlined,
      categoryId: categoryLifestyle,
      keywords: 'music am nhac',
    ),
    AppIconOption(
      key: 'palette',
      icon: Icons.palette_outlined,
      categoryId: categoryLifestyle,
      keywords: 'palette nghe thuat mau sac',
    ),
    AppIconOption(
      key: 'book',
      icon: Icons.menu_book_outlined,
      categoryId: categoryLifestyle,
      keywords: 'book sach hoc tap thu vien',
    ),
    AppIconOption(
      key: 'school',
      icon: Icons.school_outlined,
      categoryId: categoryLifestyle,
      keywords: 'school truong hoc sinh vien campus',
    ),
    AppIconOption(
      key: 'work',
      icon: Icons.work_outline_rounded,
      categoryId: categoryLifestyle,
      keywords: 'work van phong cong viec',
    ),
    AppIconOption(
      key: 'groups',
      icon: Icons.groups_outlined,
      categoryId: categoryLifestyle,
      keywords: 'groups cong dong nhom o ghep',
    ),
    AppIconOption(
      key: 'celebration',
      icon: Icons.celebration_outlined,
      categoryId: categoryLifestyle,
      keywords: 'celebration le hoi vui ve',
    ),
    AppIconOption(
      key: 'camera',
      icon: Icons.camera_alt_outlined,
      categoryId: categoryLifestyle,
      keywords: 'camera anh an ninh',
    ),
    AppIconOption(
      key: 'headphones',
      icon: Icons.headphones_outlined,
      categoryId: categoryLifestyle,
      keywords: 'headphones tai nghe am thanh',
    ),

    // Tiện ích, Đồ vật & Giao thông
    AppIconOption(
      key: 'key',
      icon: Icons.vpn_key_outlined,
      categoryId: categoryTravel,
      keywords: 'key chia khoa phong',
    ),
    AppIconOption(
      key: 'lock',
      icon: Icons.lock_outline_rounded,
      categoryId: categoryTravel,
      keywords: 'lock khoa an toan',
    ),
    AppIconOption(
      key: 'wifi',
      icon: Icons.wifi_outlined,
      categoryId: categoryTravel,
      keywords: 'wifi internet smart',
    ),
    AppIconOption(
      key: 'lightbulb',
      icon: Icons.lightbulb_outline_rounded,
      categoryId: categoryTravel,
      keywords: 'lightbulb den dien sang',
    ),
    AppIconOption(
      key: 'location',
      icon: Icons.location_on_outlined,
      categoryId: categoryTravel,
      keywords: 'location vi tri dia diem',
    ),
    AppIconOption(
      key: 'explore',
      icon: Icons.explore_outlined,
      categoryId: categoryTravel,
      keywords: 'explore la ban kham pha',
    ),
    AppIconOption(
      key: 'map',
      icon: Icons.map_outlined,
      categoryId: categoryTravel,
      keywords: 'map ban do khu vuc',
    ),
    AppIconOption(
      key: 'car',
      icon: Icons.directions_car_outlined,
      categoryId: categoryTravel,
      keywords: 'car o to bai do xe',
    ),
    AppIconOption(
      key: 'motorbike',
      icon: Icons.two_wheeler_outlined,
      categoryId: categoryTravel,
      keywords: 'motorbike xe may',
    ),
    AppIconOption(
      key: 'bike',
      icon: Icons.directions_bike_outlined,
      categoryId: categoryTravel,
      keywords: 'bike xe dap',
    ),
    AppIconOption(
      key: 'train',
      icon: Icons.train_outlined,
      categoryId: categoryTravel,
      keywords: 'train tau dien metro station',
    ),
    AppIconOption(
      key: 'flight',
      icon: Icons.flight_outlined,
      categoryId: categoryTravel,
      keywords: 'flight may bay san bay',
    ),
    AppIconOption(
      key: 'anchor',
      icon: Icons.anchor_outlined,
      categoryId: categoryTravel,
      keywords: 'anchor mo neo cang',
    ),
    AppIconOption(
      key: 'globe',
      icon: Icons.public_outlined,
      categoryId: categoryTravel,
      keywords: 'globe qua dia cau quoc te',
    ),
  ];

  static final Map<String, IconData> _iconMap = {
    for (final option in icons) option.key: option.icon,
  };

  static IconData? findByKey(String? key) {
    if (key == null) return null;
    return _iconMap[key];
  }
}

/// Bộ chọn icon tái sử dụng: dải chọn nhanh + nút mở Bottom Sheet tìm kiếm & lọc nhóm.
class AppIconPicker extends StatelessWidget {
  final String selectedIconKey;
  final Color activeColor;
  final List<AppIconOption> icons;
  final List<AppIconCategory>? categories;
  final ValueChanged<String> onChanged;
  final String? labelText;
  final String? seeAllText;
  final String? sheetTitle;
  final String? searchHint;
  final String? emptyText;
  final int quickPickCount;

  const AppIconPicker({
    super.key,
    required this.selectedIconKey,
    required this.onChanged,
    this.activeColor = DefaultColors.primary,
    this.icons = AppIconCatalog.icons,
    this.categories,
    this.labelText,
    this.seeAllText,
    this.sheetTitle,
    this.searchHint,
    this.emptyText,
    this.quickPickCount = 10,
  });

  Future<void> _openSheet(BuildContext context) async {
    final picked = await AppIconPickerSheet.show(
      context,
      selectedIconKey: selectedIconKey,
      activeColor: activeColor,
      icons: icons,
      categories: categories,
      title: sheetTitle,
      searchHint: searchHint,
      emptyText: emptyText,
    );
    if (picked != null) {
      onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final quickIcons = <AppIconOption>[...icons.take(quickPickCount)];
    if (!quickIcons.any((o) => o.key == selectedIconKey)) {
      final currentOption =
          icons.where((o) => o.key == selectedIconKey).firstOrNull;
      if (currentOption != null) {
        quickIcons.insert(0, currentOption);
      }
    }

    final resolvedSeeAll =
        seeAllText ?? t('workspaceSeeAllIcons', {'count': '${icons.length}'});

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (labelText != null)
              Text(
                labelText!,
                style: const TextStyle(
                  fontSize: FontSizes.small,
                  fontWeight: FontWeight.w600,
                  color: DefaultColors.textSecondary,
                ),
              )
            else
              const SizedBox.shrink(),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _openSheet(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      resolvedSeeAll,
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        fontWeight: FontWeight.w600,
                        color: DefaultColors.primary,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: DefaultColors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 46,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: quickIcons.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              if (index == quickIcons.length) {
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openSheet(context),
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: DefaultColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: DefaultColors.primary.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Icon(
                      Icons.apps_rounded,
                      size: 22,
                      color: DefaultColors.primary,
                    ),
                  ),
                );
              }

              final option = quickIcons[index];
              final isSelected = option.key == selectedIconKey;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onChanged(option.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? activeColor.withValues(alpha: 0.14)
                        : DefaultColors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? activeColor : DefaultColors.border,
                      width: isSelected ? 1.8 : 1,
                    ),
                  ),
                  child: Icon(
                    option.icon,
                    size: 22,
                    color: isSelected
                        ? activeColor
                        : DefaultColors.textSecondary,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Bottom Sheet chọn Icon có thanh tìm kiếm và bộ lọc theo nhóm.
class AppIconPickerSheet extends StatefulWidget {
  final String selectedIconKey;
  final Color activeColor;
  final List<AppIconOption> icons;
  final List<AppIconCategory>? categories;
  final String? title;
  final String? searchHint;
  final String? emptyText;

  const AppIconPickerSheet({
    super.key,
    required this.selectedIconKey,
    required this.activeColor,
    this.icons = AppIconCatalog.icons,
    this.categories,
    this.title,
    this.searchHint,
    this.emptyText,
  });

  static Future<String?> show(
    BuildContext context, {
    required String selectedIconKey,
    Color activeColor = DefaultColors.primary,
    List<AppIconOption> icons = AppIconCatalog.icons,
    List<AppIconCategory>? categories,
    String? title,
    String? searchHint,
    String? emptyText,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DefaultColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AppIconPickerSheet(
        selectedIconKey: selectedIconKey,
        activeColor: activeColor,
        icons: icons,
        categories: categories,
        title: title,
        searchHint: searchHint,
        emptyText: emptyText,
      ),
    );
  }

  @override
  State<AppIconPickerSheet> createState() => _AppIconPickerSheetState();
}

class _AppIconPickerSheetState extends State<AppIconPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  late final List<AppIconCategory> _categories;
  String _selectedCategoryId = AppIconCatalog.categoryAll;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _categories = widget.categories ?? AppIconCatalog.defaultCategories();
    if (_categories.isNotEmpty) {
      _selectedCategoryId = _categories.first.id;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AppIconOption> get _filteredIcons {
    final normalizedQuery =
        FunctionHelper.stripDiacritics(_query).toLowerCase().trim();

    return widget.icons.where((option) {
      if (_selectedCategoryId != AppIconCatalog.categoryAll &&
          option.categoryId != _selectedCategoryId) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;
      return option.key.toLowerCase().contains(normalizedQuery) ||
          option.keywords.toLowerCase().contains(normalizedQuery);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredIcons;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: DefaultColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title ?? t('workspacePickIconTitle'),
                        style: const TextStyle(
                          fontSize: FontSizes.medium,
                          fontWeight: FontWeight.bold,
                          color: DefaultColors.primary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: DefaultColors.textSecondary,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: AppTextField(
                  controller: _searchController,
                  hintText: widget.searchHint ?? t('workspaceSearchIconHint'),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: DefaultColors.textSecondary,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.clear_rounded,
                            size: 18,
                            color: DefaultColors.textSecondary,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _query = '';
                            });
                          },
                        )
                      : null,
                  onChanged: (val) {
                    setState(() {
                      _query = val;
                    });
                  },
                ),
              ),
              if (_categories.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = _categories[index];
                      final isSelected = _selectedCategoryId == cat.id;
                      return ChoiceChip(
                        label: Text(
                          cat.label,
                          style: TextStyle(
                            fontSize: FontSizes.small,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected
                                ? DefaultColors.white
                                : DefaultColors.textPrimary,
                          ),
                        ),
                        selected: isSelected,
                        showCheckmark: false,
                        selectedColor: widget.activeColor,
                        backgroundColor: DefaultColors.background,
                        side: BorderSide(
                          color: isSelected
                              ? widget.activeColor
                              : DefaultColors.border,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        onSelected: (_) {
                          setState(() {
                            _selectedCategoryId = cat.id;
                          });
                        },
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          widget.emptyText ?? t('fields.noOptions'),
                          style: const TextStyle(
                            color: DefaultColors.textSecondary,
                            fontSize: FontSizes.standard,
                          ),
                        ),
                      )
                    : GridView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final option = filtered[index];
                          final isSelected =
                              option.key == widget.selectedIconKey;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.of(context).pop(option.key),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? widget.activeColor.withValues(alpha: 0.14)
                                    : DefaultColors.background,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? widget.activeColor
                                      : DefaultColors.border,
                                  width: isSelected ? 1.8 : 1,
                                ),
                              ),
                              child: Icon(
                                option.icon,
                                size: 26,
                                color: isSelected
                                    ? widget.activeColor
                                    : DefaultColors.textPrimary,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
