import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/features/notification/presentation/bloc/notification_badge_cubit.dart';

/// Cubit badge do `MyApp` cung cấp (không có khi test dựng màn riêng).
NotificationBadgeCubit? notificationBadgeCubitOf(BuildContext context) {
  try {
    return context.read<NotificationBadgeCubit>();
  } on ProviderNotFoundException {
    return null;
  }
}

/// Gắn số thông báo chưa đọc lên [child]. Không có cubit hoặc số = 0 thì chỉ hiện [child].
class NotificationBadge extends StatelessWidget {
  final Widget child;

  const NotificationBadge({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final cubit = notificationBadgeCubitOf(context);
    if (cubit == null) return child;

    return BlocBuilder<NotificationBadgeCubit, int>(
      bloc: cubit,
      builder: (context, count) => Badge(
        isLabelVisible: count > 0,
        backgroundColor: DefaultColors.danger,
        label: Text(count > 99 ? '99+' : '$count'),
        child: child,
      ),
    );
  }
}
