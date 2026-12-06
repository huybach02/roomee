import 'package:flutter/material.dart';
import 'package:roomee/features/room/presentation/screens/list_room_screen.dart';

class RoomScreen extends StatelessWidget {
  final String workspaceId;
  final bool isActive;

  const RoomScreen({
    super.key,
    required this.workspaceId,
    this.isActive = true,
  });

  @override
  Widget build(BuildContext context) {
    return ListRoomScreen(workspaceId: workspaceId, isActive: isActive);
  }
}
