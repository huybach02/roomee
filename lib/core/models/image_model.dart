class ImageModel {
  final String id;
  final String path;
  final String url;
  final int sortOrder;

  const ImageModel({
    this.id = '',
    required this.path,
    required this.url,
    this.sortOrder = 0,
  });

  factory ImageModel.fromJson(Map<String, dynamic> json) {
    return ImageModel(
      id: json['id']?.toString() ?? '',
      path: json['path'] as String? ?? '',
      url: json['url'] as String? ?? (json['path'] as String? ?? ''),
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'path': path,
      'url': url,
      'sortOrder': sortOrder,
    };
  }
}
