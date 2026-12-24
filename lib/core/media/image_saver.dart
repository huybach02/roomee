import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:gal/gal.dart';

/// Tải ảnh từ link công khai và lưu vào thư viện ảnh của máy.
class ImageSaver {
  /// Dio riêng: ảnh nằm ở máy chủ khác nên không được gửi kèm token đăng nhập.
  final Dio _dio;

  ImageSaver({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 60),
            ),
          );

  /// Tải xong tất cả rồi mới lưu, để lỗi mạng giữa chừng không lưu dở dang.
  Future<void> saveAll(List<String> urls) async {
    final images = await Future.wait(urls.map(_download));
    final time = DateTime.now().millisecondsSinceEpoch;
    for (final (index, bytes) in images.indexed) {
      await Gal.putImageBytes(bytes, name: 'roomee_${time}_$index');
    }
  }

  Future<Uint8List> _download(String url) async {
    final response = await _dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  }
}
