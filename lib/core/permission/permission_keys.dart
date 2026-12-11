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
}
