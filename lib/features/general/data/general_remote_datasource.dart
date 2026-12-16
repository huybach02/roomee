import 'dart:io';
import 'package:dio/dio.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';

class GeneralRemoteDataSource extends BaseService {
  GeneralRemoteDataSource({super.client});

  Future<ApiResponse<List<ProvinceModel>>> getProvinces() {
    return getDataAll<List<ProvinceModel>>(
      '/general/provinces',
      fromJsonT: (json) => (json as List)
          .map((e) => ProvinceModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<ApiResponse<List<WardModel>>> getWardsByProvince(int provinceId) {
    return getDataAll<List<WardModel>>(
      '/general/provinces/$provinceId/wards',
      fromJsonT: (json) => (json as List)
          .map((e) => WardModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<ApiResponse<List<ImageModel>>> uploadImages(
    List<File> files, {
    String? workspaceId,
    String? scope,
    ProgressCallback? onSendProgress,
  }) async {
    final formData = FormData();
    if (workspaceId != null && workspaceId.trim().isNotEmpty) {
      formData.fields.add(MapEntry('workspaceId', workspaceId.trim()));
    }

    if (scope != null) {
      formData.fields.add(MapEntry('scope', scope));
    }

    for (final file in files) {
      final fileName = file.path.split(Platform.pathSeparator).last;
      formData.files.add(
        MapEntry(
          'files',
          await MultipartFile.fromFile(file.path, filename: fileName),
        ),
      );
    }

    return postDataWithFile<List<ImageModel>>(
      '/general/upload',
      formData: formData,
      onSendProgress: onSendProgress,
      options: Options(
        contentType: Headers.multipartFormDataContentType,
        sendTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
      ),
      fromJsonT: (json) => (json as List)
          .map((e) => ImageModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
