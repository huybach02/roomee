/// Tên quyền (`module.action`) — đồng bộ với `PERMISSION_CATALOG` của backend.
class Perm {
  Perm._();

  static const String roomView = 'room.view';
  static const String roomCreate = 'room.create';
  static const String roomEdit = 'room.edit';
  static const String roomDelete = 'room.delete';

  static const String staffView = 'staff.view';
  static const String staffCreate = 'staff.create';
  static const String staffEdit = 'staff.edit';
  static const String staffDelete = 'staff.delete';

  static const String serviceFeeView = 'serviceFee.view';
  static const String serviceFeeEdit = 'serviceFee.edit';

  static const String listingView = 'listing.view';
  static const String listingCreate = 'listing.create';
  static const String listingEdit = 'listing.edit';
  static const String listingDelete = 'listing.delete';

  static const String chatView = 'chat.view';
  static const String chatReply = 'chat.reply';
}
