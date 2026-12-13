import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_history_model.dart';
import 'package:roomee/features/service_fee/presentation/bloc/service_fee_history_cubit.dart';
import 'package:roomee/utils/function_helper.dart';

class ServiceFeeHistorySheet extends StatelessWidget {
  final String feeName;

  const ServiceFeeHistorySheet({super.key, required this.feeName});

  static Future<void> show(
    BuildContext context, {
    required String workspaceId,
    required String serviceFeeId,
    required String feeName,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DefaultColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => BlocProvider<ServiceFeeHistoryCubit>(
        create: (_) => ServiceFeeHistoryCubit(
          workspaceId: workspaceId,
          serviceFeeId: serviceFeeId,
        )..load(),
        child: ServiceFeeHistorySheet(feeName: feeName),
      ),
    );
  }

  Widget _buildRow(ServiceFeeHistoryModel item) {
    final changedBy = item.changedByName?.trim();
    final time = FunctionHelper.formatDateTime(item.createdAt);
    final meta = [
      if (changedBy != null && changedBy.isNotEmpty) changedBy,
      if (time.isNotEmpty) time,
    ].join(' • ');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(
            Icons.history_rounded,
            size: 16,
            color: DefaultColors.textSecondary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.priceChangeText,
                style: const TextStyle(
                  fontSize: FontSizes.standard,
                  fontWeight: FontWeight.w600,
                  color: DefaultColors.textPrimary,
                ),
              ),
              if (meta.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  meta,
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBody(ServiceFeeHistoryState state) {
    if (state is ServiceFeeHistoryLoading ||
        state is ServiceFeeHistoryInitial) {
      return const SizedBox(
        height: 120,
        child: Center(
          child: CircularProgressIndicator(color: DefaultColors.primary),
        ),
      );
    }

    if (state is ServiceFeeHistoryFailure) {
      return AppEmptyState(
        icon: Icons.error_outline_rounded,
        iconColor: DefaultColors.danger,
        title: state.message,
      );
    }

    final items = state is ServiceFeeHistoryLoaded
        ? state.items
        : const <ServiceFeeHistoryModel>[];
    if (items.isEmpty) {
      return AppEmptyState(
        icon: Icons.history_rounded,
        title: t('serviceFeeHistoryEmpty'),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      itemCount: items.length,
      separatorBuilder: (context, index) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Divider(height: 1, color: DefaultColors.divider),
      ),
      itemBuilder: (context, index) => _buildRow(items[index]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: DefaultColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              t('serviceFeeHistoryTitle'),
              style: const TextStyle(
                fontSize: FontSizes.medium,
                fontWeight: FontWeight.bold,
                color: DefaultColors.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              feeName,
              style: const TextStyle(
                fontSize: FontSizes.small,
                color: DefaultColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.6,
              ),
              child:
                  BlocBuilder<ServiceFeeHistoryCubit, ServiceFeeHistoryState>(
                    builder: (context, state) => _buildBody(state),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
