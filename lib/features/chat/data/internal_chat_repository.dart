import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';
import 'package:roomee/features/chat/data/chat_remote_datasource.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';

/// Chat giữa chủ trọ và nhân sự. Các thao tác trên tin dùng chung với chat người thuê,
/// chỉ khác đường dẫn, nên luôn để trống `workspaceId`.
abstract class IInternalChatRepository implements IChatRepository {
  /// Nhóm chung và mọi người ở từng khu trọ mà người dùng vào được.
  Future<List<InternalChatWorkspaceModel>> getInternalWorkspaces();
  Future<InternalConversationModel> getInternalConversation(String id);

  /// Lấy cuộc trò chuyện, chưa có thì server tạo. [userId] null là nhóm chung.
  Future<InternalConversationModel> openInternal(
    String workspaceId, {
    String? userId,
  });
}

class InternalChatRemoteDataSource extends ChatRemoteDataSource {
  InternalChatRemoteDataSource({super.client});

  static const String _endpoint = '/chat/internal';

  @override
  String conversationPath(String id, String? workspaceId) =>
      '$_endpoint/conversations/$id';

  static InternalConversationModel _parseConversation(dynamic json) =>
      InternalConversationModel.fromJson(json as Map<String, dynamic>);

  Future<ApiResponse<List<InternalChatWorkspaceModel>>>
  getInternalWorkspaces() {
    return getDataAll<List<InternalChatWorkspaceModel>>(
      _endpoint,
      fromJsonT: (json) => (json as List<dynamic>)
          .map(
            (e) =>
                InternalChatWorkspaceModel.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  Future<ApiResponse<InternalConversationModel>> getInternalConversation(
    String id,
  ) {
    return get<InternalConversationModel>(
      conversationPath(id, null),
      fromJsonT: _parseConversation,
    );
  }

  Future<ApiResponse<InternalConversationModel>> openInternal(
    String workspaceId, {
    String? userId,
  }) {
    final target = userId != null ? 'direct/$userId' : 'group';
    return putData<InternalConversationModel>(
      '$_endpoint/workspaces/$workspaceId/$target',
      fromJsonT: _parseConversation,
    );
  }
}

class InternalChatRepository extends ChatRepository
    implements IInternalChatRepository {
  final InternalChatRemoteDataSource _internalDataSource;

  InternalChatRepository({InternalChatRemoteDataSource? remoteDataSource})
    : this._(remoteDataSource ?? InternalChatRemoteDataSource());

  InternalChatRepository._(this._internalDataSource)
    : super(remoteDataSource: _internalDataSource);

  T _requireData<T>(ApiResponse<T> response) =>
      response.data ??
      (throw ServerException(message: t('errors.invalidServerResponse')));

  @override
  Future<List<InternalChatWorkspaceModel>> getInternalWorkspaces() async =>
      _requireData(await _internalDataSource.getInternalWorkspaces());

  @override
  Future<InternalConversationModel> getInternalConversation(String id) async =>
      _requireData(await _internalDataSource.getInternalConversation(id));

  @override
  Future<InternalConversationModel> openInternal(
    String workspaceId, {
    String? userId,
  }) async => _requireData(
    await _internalDataSource.openInternal(workspaceId, userId: userId),
  );
}
