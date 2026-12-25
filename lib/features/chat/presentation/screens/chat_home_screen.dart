import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/widgets/app_segmented_select.dart';
import 'package:roomee/features/chat/presentation/screens/chat_workspace_list_screen.dart';
import 'package:roomee/features/chat/presentation/screens/internal_chat_list_screen.dart';

/// Tab Nhắn tin của chủ trọ và nhân sự: chat với khách thuê và chat nội bộ.
class ChatHomeScreen extends StatefulWidget {
  const ChatHomeScreen({super.key});

  @override
  State<ChatHomeScreen> createState() => _ChatHomeScreenState();
}

class _ChatHomeScreenState extends State<ChatHomeScreen> {
  /// null khi người dùng chưa tự chọn.
  bool? _isInternal;

  @override
  Widget build(BuildContext context) {
    // Dịch lại khi đổi ngôn ngữ lúc tab đang được giữ trong IndexedStack.
    Localizations.localeOf(context);
    // Không xem được tin của khách ở khu trọ nào thì mở sẵn mục Nội bộ.
    final hasTenantChat = context.select<PermissionCubit, bool>(
      (cubit) =>
          !cubit.state.isLoaded ||
          cubit.state.byWorkspace.values.any((p) => p.can(Perm.chatView)),
    );
    final isInternal = _isInternal ?? !hasTenantChat;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: AppSegmentedSelect<bool>(
            selected: isInternal,
            options: [
              AppSelectOption(value: false, label: t('chatTabTenants')),
              AppSelectOption(value: true, label: t('chatTabInternal')),
            ],
            onChanged: (value) => setState(() => _isInternal = value),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: isInternal ? 1 : 0,
            children: const [
              ChatWorkspaceListScreen(),
              InternalChatListScreen(),
            ],
          ),
        ),
      ],
    );
  }
}
