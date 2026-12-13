import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/service_fee/presentation/bloc/service_fee_bloc.dart';
import 'package:roomee/features/service_fee/presentation/widgets/service_fee_card.dart';

class ServiceFeeScreen extends StatefulWidget {
  final String workspaceId;

  /// `true` → render inline trong tab Quản lý trọ (không AppBar, không nút back).
  final bool embedded;

  const ServiceFeeScreen({
    super.key,
    required this.workspaceId,
    this.embedded = false,
  });

  @override
  State<ServiceFeeScreen> createState() => _ServiceFeeScreenState();
}

class _ServiceFeeScreenState extends State<ServiceFeeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void didUpdateWidget(covariant ServiceFeeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspaceId != widget.workspaceId) _load();
  }

  void _load() {
    context.read<ServiceFeeBloc>().add(
      ServiceFeeLoadEvent(workspaceId: widget.workspaceId),
    );
  }

  Widget _buildHeader(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Text(
        t('serviceFeeCount', {'count': count.toString()}),
        style: const TextStyle(
          fontSize: FontSizes.standard,
          fontWeight: FontWeight.bold,
          color: DefaultColors.primary,
        ),
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return AppEmptyState(
      icon: Icons.error_outline_rounded,
      iconColor: DefaultColors.danger,
      title: message,
      action: SizedBox(
        width: 140,
        child: AppButton(
          text: t('retry'),
          type: AppButtonType.outline,
          onPressed: _load,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = BlocBuilder<ServiceFeeBloc, ServiceFeeState>(
      builder: (context, state) {
        final loaded = state is ServiceFeeLoaded &&
                state.workspaceId == widget.workspaceId
            ? state
            : null;

        Widget body;
        if (state is ServiceFeeFailure) {
          body = _buildErrorState(state.message);
        } else if (loaded == null) {
          body = const Center(
            child: CircularProgressIndicator(color: DefaultColors.primary),
          );
        } else if (loaded.fees.isEmpty) {
          body = AppEmptyState(
            icon: Icons.receipt_long_outlined,
            title: t('serviceFeeEmptyTitle'),
            subtitle: t('serviceFeeEmptySubtitle'),
          );
        } else {
          body = RefreshIndicator(
            onRefresh: () async => _load(),
            color: DefaultColors.primary,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: loaded.fees.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) =>
                  ServiceFeeCard(fee: loaded.fees[index]),
            ),
          );
        }

        return Column(
          children: [
            _buildHeader(loaded?.fees.length ?? 0),
            Expanded(child: body),
          ],
        );
      },
    );

    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: DefaultColors.background,
      appBar: AppBar(
        backgroundColor: DefaultColors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: DefaultColors.primary,
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          t('serviceFeeTitle'),
          style: const TextStyle(
            color: DefaultColors.primary,
            fontSize: FontSizes.medium,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: content,
    );
  }
}
