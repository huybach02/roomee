import 'dart:async';

import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/chat/data/chat_remote_datasource.dart';

abstract class IChatRepository {
  /// Phát sau khi chính thiết bị này gửi, thu hồi, xoá tin, đánh dấu đã đọc hoặc ghim.
  /// Server không gửi realtime về thiết bị thao tác, nên danh sách cần nghe thêm luồng này.
  Stream<void> get onLocalChange;

  Future<PaginationModel<TenantConversationModel>> getConversations({
    Map<String, dynamic>? queryParameters,
  });
  Future<TenantConversationModel> getConversationById(String id);
  Future<ListingChatContextModel> getListingContext(String listingId);

  /// Số cuộc trò chuyện cần chú ý, hiện trên tab Nhắn tin.
  Future<ChatBadgeCount> getBadge();

  /// Các khu trọ người dùng xem được tin nhắn, kèm bộ đếm.
  Future<List<ChatWorkspaceSummaryModel>> getWorkspaceSummaries();
  Future<PaginationModel<WorkspaceConversationModel>> getWorkspaceConversations(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  });
  Future<WorkspaceConversationDetailModel> getWorkspaceConversationDetail(
    String workspaceId,
    String id,
  );

  /// Những người người dùng nhắc được trong cuộc trò chuyện.
  Future<List<ChatMentionModel>> getMentionables(
    String? workspaceId,
    String id,
  );
  Future<void> join(String workspaceId, String id);
  Future<void> leave(String workspaceId, String id);
  Future<void> removeMember(String workspaceId, String id, String userId);

  /// Các hàm dưới nhận `workspaceId` khi gọi từ phía khu trọ, null là người thuê.
  ///
  /// Tin mới nhất trước; [before] là `seq` của tin cũ nhất đang có.
  Future<List<ChatMessageModel>> getMessages(
    String conversationId, {
    String? workspaceId,
    int? before,
    required int limit,
  });
  Future<SendMessageResult> sendMessage(
    String conversationId, {
    required String content,
    required String clientId,
    List<String> imagePaths = const [],
    String? replyToId,
    String? listingId,
    String? workspaceId,
    bool isInternal = false,
  });

  /// Gửi khi chưa có cuộc trò chuyện: server tự tạo và kèm thẻ tin đăng.
  Future<SendMessageResult> sendFromListing(
    String listingId, {
    required String content,
    required String clientId,
    List<String> imagePaths = const [],
    String? replyToId,
  });
  /// Thu hồi tin của mình ở mọi phía, trả về tin sau khi thu hồi.
  Future<ChatMessageModel> recallMessage(
    String conversationId,
    String messageId, {
    String? workspaceId,
  });

  /// Tin ghim sau đứng trước.
  Future<List<ChatMessageModel>> getPins(
    String conversationId, {
    String? workspaceId,
  });

  /// Ghim hoặc bỏ ghim. Trả về tin vừa đổi rồi tới tin hệ thống báo việc đó (nếu có đổi).
  Future<List<ChatMessageModel>> setPinned(
    String conversationId,
    String messageId, {
    required bool isPinned,
    String? workspaceId,
  });

  /// Đặt reaction của mình, null là bỏ. Trả về tin sau khi đổi.
  Future<ChatMessageModel> react(
    String conversationId,
    String messageId,
    String? emoji, {
    String? workspaceId,
  });

  /// Xoá tin chỉ ở phía mình.
  Future<void> hideMessage(
    String conversationId,
    String messageId, {
    String? workspaceId,
  });

  /// Phía bên kia đã đọc tới đâu.
  Future<List<ChatReadModel>> getReads(
    String conversationId, {
    String? workspaceId,
  });

  /// Báo cho phía bên kia là mình đang nhập tin.
  Future<void> sendTyping(String conversationId, {String? workspaceId});
  Future<void> markRead(
    String conversationId,
    int seq, {
    String? workspaceId,
  });

  /// Ghim hoặc bỏ ghim cuộc trò chuyện, chỉ ở phía mình.
  Future<void> setConversationPinned(
    String conversationId, {
    required bool isPinned,
    String? workspaceId,
  });
}

class ChatRepository implements IChatRepository {
  /// Dùng chung giữa các instance vì mỗi Bloc tự tạo repository.
  static final StreamController<void> _localChanges =
      StreamController<void>.broadcast();

  final ChatRemoteDataSource _remoteDataSource;

  ChatRepository({ChatRemoteDataSource? remoteDataSource})
    : _remoteDataSource = remoteDataSource ?? ChatRemoteDataSource();

  T _requireData<T>(T? data) {
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Stream<void> get onLocalChange => _localChanges.stream;

  @override
  Future<PaginationModel<TenantConversationModel>> getConversations({
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _remoteDataSource.getConversations(
      queryParameters: queryParameters,
    );
    return _requireData(response.data);
  }

  @override
  Future<TenantConversationModel> getConversationById(String id) async {
    final response = await _remoteDataSource.getConversationById(id);
    return _requireData(response.data);
  }

  @override
  Future<ListingChatContextModel> getListingContext(String listingId) async {
    final response = await _remoteDataSource.getListingContext(listingId);
    return _requireData(response.data);
  }

  @override
  Future<List<ChatMessageModel>> getMessages(
    String conversationId, {
    String? workspaceId,
    int? before,
    required int limit,
  }) async {
    final response = await _remoteDataSource.getMessages(
      conversationId,
      workspaceId: workspaceId,
      queryParameters: {
        if (before != null) 'before': '$before',
        'limit': limit,
      },
    );
    return _requireData(response.data);
  }

  @override
  Future<SendMessageResult> sendMessage(
    String conversationId, {
    required String content,
    required String clientId,
    List<String> imagePaths = const [],
    String? replyToId,
    String? listingId,
    String? workspaceId,
    bool isInternal = false,
  }) async {
    final response = await _remoteDataSource.sendMessage(conversationId, {
      'content': content,
      'imagePaths': imagePaths,
      'replyToId': ?replyToId,
      'clientId': clientId,
      'listingId': ?listingId,
      if (isInternal) 'isInternal': true,
    }, workspaceId: workspaceId);
    final result = _requireData(response.data);
    _localChanges.add(null);
    return result;
  }

  @override
  Future<SendMessageResult> sendFromListing(
    String listingId, {
    required String content,
    required String clientId,
    List<String> imagePaths = const [],
    String? replyToId,
  }) async {
    final response = await _remoteDataSource.sendFromListing(listingId, {
      'content': content,
      'imagePaths': imagePaths,
      'replyToId': ?replyToId,
      'clientId': clientId,
    });
    final result = _requireData(response.data);
    _localChanges.add(null);
    return result;
  }

  @override
  Future<ChatMessageModel> recallMessage(
    String conversationId,
    String messageId, {
    String? workspaceId,
  }) async {
    final response = await _remoteDataSource.recallMessage(
      conversationId,
      messageId,
      workspaceId: workspaceId,
    );
    final message = _requireData(response.data);
    _localChanges.add(null);
    return message;
  }

  @override
  Future<List<ChatMessageModel>> getPins(
    String conversationId, {
    String? workspaceId,
  }) async {
    final response = await _remoteDataSource.getPins(
      conversationId,
      workspaceId: workspaceId,
    );
    return _requireData(response.data);
  }

  @override
  Future<List<ChatMessageModel>> setPinned(
    String conversationId,
    String messageId, {
    required bool isPinned,
    String? workspaceId,
  }) async {
    final response = await _remoteDataSource.setPinned(
      conversationId,
      messageId,
      isPinned: isPinned,
      workspaceId: workspaceId,
    );
    final messages = _requireData(response.data);
    _localChanges.add(null);
    return messages;
  }

  @override
  Future<ChatMessageModel> react(
    String conversationId,
    String messageId,
    String? emoji, {
    String? workspaceId,
  }) async {
    final response = await _remoteDataSource.react(
      conversationId,
      messageId,
      emoji,
      workspaceId: workspaceId,
    );
    return _requireData(response.data);
  }

  @override
  Future<void> hideMessage(
    String conversationId,
    String messageId, {
    String? workspaceId,
  }) async {
    await _remoteDataSource.hideMessage(
      conversationId,
      messageId,
      workspaceId: workspaceId,
    );
    _localChanges.add(null);
  }

  @override
  Future<List<ChatReadModel>> getReads(
    String conversationId, {
    String? workspaceId,
  }) async {
    final response = await _remoteDataSource.getReads(
      conversationId,
      workspaceId: workspaceId,
    );
    return _requireData(response.data);
  }

  @override
  Future<void> sendTyping(String conversationId, {String? workspaceId}) async {
    await _remoteDataSource.sendTyping(
      conversationId,
      workspaceId: workspaceId,
    );
  }

  @override
  Future<void> markRead(
    String conversationId,
    int seq, {
    String? workspaceId,
  }) async {
    await _remoteDataSource.markRead(
      conversationId,
      seq,
      workspaceId: workspaceId,
    );
    _localChanges.add(null);
  }

  @override
  Future<void> setConversationPinned(
    String conversationId, {
    required bool isPinned,
    String? workspaceId,
  }) async {
    await _remoteDataSource.setConversationPinned(
      conversationId,
      isPinned: isPinned,
      workspaceId: workspaceId,
    );
    _localChanges.add(null);
  }

  @override
  Future<ChatBadgeCount> getBadge() async {
    final response = await _remoteDataSource.getBadge();
    return _requireData(response.data);
  }

  @override
  Future<List<ChatWorkspaceSummaryModel>> getWorkspaceSummaries() async {
    final response = await _remoteDataSource.getWorkspaceSummaries();
    return _requireData(response.data);
  }

  @override
  Future<PaginationModel<WorkspaceConversationModel>> getWorkspaceConversations(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _remoteDataSource.getWorkspaceConversations(
      workspaceId,
      queryParameters: queryParameters,
    );
    return _requireData(response.data);
  }

  @override
  Future<WorkspaceConversationDetailModel> getWorkspaceConversationDetail(
    String workspaceId,
    String id,
  ) async {
    final response = await _remoteDataSource.getWorkspaceConversationDetail(
      workspaceId,
      id,
    );
    return _requireData(response.data);
  }

  @override
  Future<List<ChatMentionModel>> getMentionables(
    String? workspaceId,
    String id,
  ) async {
    final response = await _remoteDataSource.getMentionables(workspaceId, id);
    return _requireData(response.data);
  }

  @override
  Future<void> join(String workspaceId, String id) async {
    await _remoteDataSource.join(workspaceId, id);
    _localChanges.add(null);
  }

  @override
  Future<void> leave(String workspaceId, String id) async {
    await _remoteDataSource.leave(workspaceId, id);
    _localChanges.add(null);
  }

  @override
  Future<void> removeMember(
    String workspaceId,
    String id,
    String userId,
  ) async {
    await _remoteDataSource.removeMember(workspaceId, id, userId);
    _localChanges.add(null);
  }
}
