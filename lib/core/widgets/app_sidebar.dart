import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';

/// Item hiển thị trong [AppSidebar].
///
/// Chứa dữ liệu hiển thị (key, i18n key, icon) và điều kiện quyền. Việc map key
/// sang màn hình và lọc item theo quyền được xử lý ở nơi sử dụng.
class AppSidebarItem {
  final String key;
  final String labelKey;
  final IconData icon;
  final IconData activeIcon;

  /// Quyền cần có để thấy item (`null` = ai vào được workspace cũng thấy).
  final String? requiredPermission;

  /// Chỉ chủ workspace thấy.
  final bool ownerOnly;

  const AppSidebarItem({
    required this.key,
    required this.labelKey,
    required this.icon,
    IconData? activeIcon,
    this.requiredPermission,
    this.ownerOnly = false,
  }) : activeIcon = activeIcon ?? icon;
}

enum AppSidebarSide { left, right }

/// Sidebar dùng chung cho `Scaffold.drawer` (bên trái) hoặc
/// `Scaffold.endDrawer` (bên phải).
class AppSidebar extends StatelessWidget {
  final List<AppSidebarItem> items;
  final String? selectedKey;
  final ValueChanged<AppSidebarItem> onSelected;
  final AppSidebarSide side;
  final Widget? header;

  const AppSidebar({
    super.key,
    required this.items,
    required this.onSelected,
    this.selectedKey,
    this.side = AppSidebarSide.left,
    this.header,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: DefaultColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: side == AppSidebarSide.left
            ? const BorderRadius.horizontal(right: Radius.circular(20))
            : const BorderRadius.horizontal(left: Radius.circular(20)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            ?header,
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 4),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final isSelected = item.key == selectedKey;

                  return Material(
                    color: isSelected
                        ? DefaultColors.primary.withValues(alpha: 0.08)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onSelected(item),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isSelected ? item.activeIcon : item.icon,
                              size: 22,
                              color: isSelected
                                  ? DefaultColors.primary
                                  : DefaultColors.textSecondary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                t(item.labelKey),
                                style: TextStyle(
                                  fontSize: FontSizes.standardUp,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? DefaultColors.primary
                                      : DefaultColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
