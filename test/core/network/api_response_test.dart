import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/network.dart';

void main() {
  group('ApiResponse', () {
    test('parses success response correctly with json', () {
      final json = {
        'success': true,
        'message': 'Thành công',
        'data': {'id': '123', 'name': 'Roomee'},
      };

      final response = ApiResponse<Map<String, dynamic>>.fromJson(json);

      expect(response.success, isTrue);
      expect(response.message, 'Thành công');
      expect(response.data?['id'], '123');
      expect(response.data?['name'], 'Roomee');
      expect(response.errors, isNull);
    });

    test('parses error response correctly with errors payload', () {
      final json = {
        'success': false,
        'message': 'Dữ liệu không hợp lệ',
        'errors': [
          {'field': 'email', 'message': 'Email không hợp lệ'}
        ],
      };

      final response = ApiResponse<dynamic>.fromJson(json);

      expect(response.success, isFalse);
      expect(response.message, 'Dữ liệu không hợp lệ');
      expect(response.data, isNull);
      expect(response.errors, isList);
      expect((response.errors as List).first['field'], 'email');
    });

    test('parses custom entity with fromJsonT function', () {
      final json = {
        'success': true,
        'message': 'OK',
        'data': {'title': 'Phòng trọ A'},
      };

      final response = ApiResponse<String>.fromJson(
        json,
        (data) => (data as Map<String, dynamic>)['title'] as String,
      );

      expect(response.success, isTrue);
      expect(response.data, 'Phòng trọ A');
    });
  });

  group('ApiException.fromDioException', () {
    final dummyRequestOptions = RequestOptions(path: '/test');

    test('maps connectionError to ServerUnreachableException', () {
      final dioException = DioException(
        requestOptions: dummyRequestOptions,
        type: DioExceptionType.connectionError,
        message: 'Connection refused',
      );

      final exception = ApiException.fromDioException(dioException);
      expect(exception, isA<ServerUnreachableException>());
    });

    test('maps connectionTimeout to TimeoutException', () {
      final dioException = DioException(
        requestOptions: dummyRequestOptions,
        type: DioExceptionType.connectionTimeout,
      );

      final exception = ApiException.fromDioException(dioException);
      expect(exception, isA<TimeoutException>());
    });

    test('maps 401 badResponse to UnauthorizedException with custom message', () {
      final dioException = DioException(
        requestOptions: dummyRequestOptions,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: dummyRequestOptions,
          statusCode: 401,
          data: {
            'success': false,
            'message': 'Token không hợp lệ hoặc đã hết hạn',
          },
        ),
      );

      final exception = ApiException.fromDioException(dioException);
      expect(exception, isA<UnauthorizedException>());
      expect(exception.message, 'Token không hợp lệ hoặc đã hết hạn');
      expect(exception.statusCode, 401);
    });

    test('maps 400 badResponse to ClientException with errors', () {
      final dioException = DioException(
        requestOptions: dummyRequestOptions,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: dummyRequestOptions,
          statusCode: 400,
          data: {
            'success': false,
            'message': 'Dữ liệu đầu vào sai',
            'errors': {'email': 'Email đã tồn tại'},
          },
        ),
      );

      final exception = ApiException.fromDioException(dioException);
      expect(exception, isA<ClientException>());
      expect(exception.message, 'Dữ liệu đầu vào sai');
      expect(exception.statusCode, 400);
      expect(exception.errors, isMap);
    });

    test('maps 500 badResponse to ServerException', () {
      final dioException = DioException(
        requestOptions: dummyRequestOptions,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: dummyRequestOptions,
          statusCode: 500,
          data: {'success': false, 'message': 'Internal Server Error'},
        ),
      );

      final exception = ApiException.fromDioException(dioException);
      expect(exception, isA<ServerException>());
      expect(exception.statusCode, 500);
    });

    test('default messages resolve to localized strings when preloaded', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await AppLocalizations.preload();

      const noInternet = NoInternetException();
      expect(noInternet.message, 'Không có kết nối Internet. Vui lòng kiểm tra lại mạng.');

      const serverUnreachable = ServerUnreachableException();
      expect(
        serverUnreachable.message,
        'Không thể kết nối đến máy chủ. Vui lòng thử lại sau.',
      );

      const timeout = TimeoutException();
      expect(timeout.message, 'Hết thời gian chờ kết nối. Vui lòng thử lại.');

      const unauthorized = UnauthorizedException();
      expect(unauthorized.message, 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.');

      const forbidden = ForbiddenException();
      expect(forbidden.message, 'Bạn không có quyền thực hiện thao tác này.');

      const notFound = NotFoundException();
      expect(notFound.message, 'Không tìm thấy tài nguyên yêu cầu.');

      const badRequest = ClientException();
      expect(badRequest.message, 'Yêu cầu không hợp lệ.');

      const serverError = ServerException();
      expect(serverError.message, 'Lỗi máy chủ nội bộ. Vui lòng thử lại sau.');

      const unexpected = UnexpectedException();
      expect(unexpected.message, 'Đã xảy ra lỗi không xác định. Vui lòng thử lại.');
    });
  });
}
