enum ChatMessageType {
  text('text'),
  image('image'),
  listing('listing'),
  system('system');

  final String value;
  const ChatMessageType(this.value);

  static ChatMessageType fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => text);
}

enum ChatSenderRole {
  tenant('tenant'),
  staff('staff'),
  landlord('landlord'),
  system('system');

  final String value;
  const ChatSenderRole(this.value);

  static ChatSenderRole fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => system);
}

enum ChatSystemEvent {
  joined('joined'),
  added('added'),
  left('left'),
  removed('removed'),
  pinned('pinned'),
  unpinned('unpinned');

  final String value;
  const ChatSystemEvent(this.value);

  static ChatSystemEvent? fromValue(String? value) =>
      values.where((e) => e.value == value).firstOrNull;
}

/// Bản chụp thông tin tin đăng tại lúc gửi.
class ListingCardModel {
  final String listingId;
  final String? title;
  final num rentPrice;
  final String? coverImageUrl;
  final double? area;

  const ListingCardModel({
    required this.listingId,
    this.title,
    this.rentPrice = 0,
    this.coverImageUrl,
    this.area,
  });

  factory ListingCardModel.fromJson(Map<String, dynamic> json) {
    return ListingCardModel(
      listingId: json['listingId']?.toString() ?? '',
      title: json['title'] as String?,
      rentPrice: num.tryParse(json['rentPrice']?.toString() ?? '') ?? 0,
      coverImageUrl: json['coverImageUrl'] as String?,
      area: double.tryParse(json['area']?.toString() ?? ''),
    );
  }
}

class ChatImageModel {
  final String url;
  final String thumbnailUrl;

  const ChatImageModel({required this.url, required this.thumbnailUrl});

  factory ChatImageModel.fromJson(Map<String, dynamic> json) {
    final url = json['url'] as String? ?? '';
    return ChatImageModel(
      url: url,
      thumbnailUrl: json['thumbnailUrl'] as String? ?? url,
    );
  }
}

/// Người được nhắc trong tin, hoặc người có thể nhắc.
class ChatMentionModel {
  final String userId;
  final String? name;
  final bool isOwner;

  const ChatMentionModel({
    required this.userId,
    this.name,
    this.isOwner = false,
  });

  factory ChatMentionModel.fromJson(Map<String, dynamic> json) {
    return ChatMentionModel(
      userId: json['userId']?.toString() ?? '',
      name: json['name'] as String?,
      isOwner: json['isOwner'] as bool? ?? false,
    );
  }
}

class ChatReactionModel {
  final String emoji;
  final String userId;
  final String? name;
  final bool isOwner;

  /// Người thuê của cuộc trò chuyện, chỉ có một.
  final bool isTenant;

  const ChatReactionModel({
    required this.emoji,
    required this.userId,
    this.name,
    this.isOwner = false,
    this.isTenant = false,
  });

  /// [userId] null là hỏi về người thuê.
  bool belongsTo(String? userId) =>
      userId == null ? isTenant : this.userId == userId;

  factory ChatReactionModel.fromJson(Map<String, dynamic> json) {
    return ChatReactionModel(
      emoji: json['emoji'] as String? ?? '',
      userId: json['userId']?.toString() ?? '',
      name: json['name'] as String?,
      isOwner: json['isOwner'] as bool? ?? false,
      isTenant: json['isTenant'] as bool? ?? false,
    );
  }
}

class ChatMessageModel {
  final String id;

  /// Thứ tự tin trong cuộc trò chuyện (API trả dạng chuỗi vì là bigint).
  final int seq;
  final String conversationId;
  final ChatMessageType type;

  /// Chỉ phía khu trọ thấy.
  final bool isInternal;

  /// Đã thu hồi: không còn nội dung và ảnh.
  final bool isRecalled;
  final ChatSenderRole senderRole;
  final String? senderId;
  final String? senderName;
  final String? content;
  final List<ChatMentionModel> mentions;
  final List<ChatImageModel> images;

  /// Người thả trước đứng trước, mỗi người một reaction.
  final List<ChatReactionModel> reactions;
  final ListingCardModel? listing;
  final ChatSystemEvent? systemEvent;
  final String? systemTargetName;

  /// Chỉ có với tin báo ghim và bỏ ghim.
  final ChatSenderRole? systemTargetRole;
  final String? clientId;

  final DateTime? pinnedAt;

  /// Tin được trả lời; với tin báo ghim và bỏ ghim thì là tin được ghim.
  final ChatMessageModel? replyTo;
  final DateTime? createdAt;

  const ChatMessageModel({
    required this.id,
    required this.seq,
    required this.conversationId,
    this.type = ChatMessageType.text,
    this.isInternal = false,
    this.isRecalled = false,
    required this.senderRole,
    this.senderId,
    this.senderName,
    this.content,
    this.mentions = const [],
    this.images = const [],
    this.reactions = const [],
    this.listing,
    this.systemEvent,
    this.systemTargetName,
    this.systemTargetRole,
    this.clientId,
    this.pinnedAt,
    this.replyTo,
    this.createdAt,
  });

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final sender = json['sender'] as Map?;
    final listing = json['listing'] as Map?;
    final system = json['system'] as Map?;
    final replyTo = json['replyTo'] as Map?;
    return ChatMessageModel(
      id: json['id']?.toString() ?? '',
      seq: int.tryParse(json['seq']?.toString() ?? '') ?? 0,
      conversationId: json['conversationId']?.toString() ?? '',
      type: ChatMessageType.fromValue(json['type'] as String?),
      isInternal: json['visibility'] == 'internal',
      isRecalled: json['isRecalled'] == true,
      senderRole: ChatSenderRole.fromValue(json['senderRole'] as String?),
      senderId: sender?['id'] as String?,
      senderName: sender?['name'] as String?,
      content: json['content'] as String?,
      mentions: (json['mentions'] as List<dynamic>? ?? [])
          .map(
            (e) =>
                ChatMentionModel.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      images: (json['images'] as List<dynamic>? ?? [])
          .map(
            (e) => ChatImageModel.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      reactions: (json['reactions'] as List<dynamic>? ?? [])
          .map(
            (e) =>
                ChatReactionModel.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      listing: listing != null
          ? ListingCardModel.fromJson(Map<String, dynamic>.from(listing))
          : null,
      systemEvent: ChatSystemEvent.fromValue(system?['event'] as String?),
      systemTargetName: system?['targetName'] as String?,
      systemTargetRole: system?['targetRole'] != null
          ? ChatSenderRole.fromValue(system!['targetRole'] as String?)
          : null,
      clientId: json['clientId'] as String?,
      pinnedAt: DateTime.tryParse(json['pinnedAt']?.toString() ?? ''),
      replyTo: replyTo != null
          ? ChatMessageModel.fromJson(Map<String, dynamic>.from(replyTo))
          : null,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }

  /// Phần trích đổi khi tin gốc bị thu hồi.
  ChatMessageModel copyWith({
    ChatMessageModel? replyTo,
    List<ChatReactionModel>? reactions,
  }) => ChatMessageModel(
    id: id,
    seq: seq,
    conversationId: conversationId,
    type: type,
    isInternal: isInternal,
    isRecalled: isRecalled,
    senderRole: senderRole,
    senderId: senderId,
    senderName: senderName,
    content: content,
    mentions: mentions,
    images: images,
    reactions: reactions ?? this.reactions,
    listing: listing,
    systemEvent: systemEvent,
    systemTargetName: systemTargetName,
    systemTargetRole: systemTargetRole,
    clientId: clientId,
    pinnedAt: pinnedAt,
    replyTo: replyTo ?? this.replyTo,
    createdAt: createdAt,
  );
}

/// Một người của phía bên kia đã đọc tới tin nào.
class ChatReadModel {
  /// Rỗng ở phía người thuê: chỉ biết khu trọ đã xem, không biết là ai.
  final String userId;
  final String? name;
  final int seq;

  const ChatReadModel({this.userId = '', this.name, required this.seq});

  factory ChatReadModel.fromJson(Map<String, dynamic> json) {
    return ChatReadModel(
      userId: json['userId']?.toString() ?? '',
      name: json['name'] as String?,
      seq: int.tryParse(json['seq']?.toString() ?? '') ?? 0,
    );
  }
}

/// Người đang nhập tin.
class ChatTypingModel {
  final String userId;
  final String? name;
  final ChatSenderRole senderRole;

  const ChatTypingModel({
    required this.userId,
    this.name,
    required this.senderRole,
  });

  factory ChatTypingModel.fromJson(Map<String, dynamic> json) {
    return ChatTypingModel(
      userId: json['userId']?.toString() ?? '',
      name: json['name'] as String?,
      senderRole: ChatSenderRole.fromValue(json['senderRole'] as String?),
    );
  }
}

class SendMessageResult {
  final String conversationId;
  final List<ChatMessageModel> messages;

  const SendMessageResult({
    required this.conversationId,
    required this.messages,
  });

  factory SendMessageResult.fromJson(Map<String, dynamic> json) {
    return SendMessageResult(
      conversationId: json['conversationId']?.toString() ?? '',
      messages: (json['messages'] as List<dynamic>? ?? [])
          .map((e) => ChatMessageModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
