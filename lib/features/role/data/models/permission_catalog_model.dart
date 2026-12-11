class PermissionActionModel {
  final String key;
  final String label;

  const PermissionActionModel({required this.key, required this.label});

  factory PermissionActionModel.fromJson(Map<String, dynamic> json) {
    return PermissionActionModel(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
    );
  }
}

/// 1 module trong catalog quyền do BE trả về (`GET /general/permissions/catalog`).
class PermissionCatalogModel {
  final String module;
  final String label;
  final List<PermissionActionModel> actions;

  const PermissionCatalogModel({
    required this.module,
    required this.label,
    required this.actions,
  });

  factory PermissionCatalogModel.fromJson(Map<String, dynamic> json) {
    return PermissionCatalogModel(
      module: json['module']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      actions: (json['actions'] as List<dynamic>? ?? [])
          .map((e) => PermissionActionModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
