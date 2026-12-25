import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/models/conversation_model.dart';
import 'package:roomee/features/chat/presentation/bloc/chat_badge_cubit.dart';

/// Cubit badge do `MyApp` cung cấp (không có khi test dựng màn riêng).
ChatBadgeCubit? chatBadgeCubitOf(BuildContext context) {
  try {
    return context.read<ChatBadgeCubit>();
  } on ProviderNotFoundException {
    return null;
  }
}

/// Gắn số cuộc trò chuyện cần chú ý lên [child].
class ChatBadge extends StatelessWidget {
  final Widget child;

  const ChatBadge({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final cubit = chatBadgeCubitOf(context);
    if (cubit == null) return child;

    return BlocBuilder<ChatBadgeCubit, ChatBadgeCount>(
      bloc: cubit,
      builder: (context, state) {
        final count = state.total;
        return Badge(
          isLabelVisible: count > 0,
          backgroundColor: DefaultColors.danger,
          label: Text(count > 99 ? '99+' : '$count'),
          child: child,
        );
      },
    );
  }
}
