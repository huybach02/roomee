import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/permission/permission_gate.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/widgets/app_banner.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_draft.dart';
import 'package:roomee/features/service_fee/presentation/bloc/service_fee_bloc.dart';
import 'package:roomee/features/service_fee/presentation/widgets/service_fee_card.dart';
import 'package:roomee/features/service_fee/presentation/widgets/service_fee_history_sheet.dart';
import 'package:roomee/utils/constanst.dart';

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
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _cardKeys = {};
  bool _conflictDialogVisible = false;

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

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  ServiceFeeBloc get _bloc => context.read<ServiceFeeBloc>();

  GlobalKey _cardKey(String draftKey) =>
      _cardKeys.putIfAbsent(draftKey, () => GlobalKey());

  void _load() {
    _bloc.add(ServiceFeeLoadEvent(workspaceId: widget.workspaceId));
  }

  void _reload() => _bloc.add(const ServiceFeeReloadEvent());

  void _scrollToDraft(String draftKey) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cardContext = _cardKeys[draftKey]?.currentContext;
      if (cardContext == null) return;
      Scrollable.ensureVisible(
        cardContext,
        duration: const Duration(milliseconds: 250),
        alignment: 0.1,
      );
    });
  }

  Future<bool> _confirmDiscard() async {
    final result = await AppConfirmDialog.show(
      context,
      title: t('serviceFeeDiscardTitle'),
      message: t('serviceFeeDiscardDesc'),
      confirmText: t('serviceFeeDiscardConfirm'),
      cancelText: t('cancel'),
      isDanger: true,
    );
    return result == true;
  }

  Future<void> _cancelEdit() async {
    final state = _bloc.state;
    if (state is ServiceFeeLoaded && state.isDirty) {
      if (!await _confirmDiscard() || !mounted) return;
    }
    if (!mounted) return;
    _bloc.add(const ServiceFeeCancelEditEvent());
  }

  /// Back / nút back trên AppBar: chỉ hỏi khi đang có thay đổi chưa lưu.
  Future<void> _onPopInvoked() async {
    final state = _bloc.state;
    final isEditing = state is ServiceFeeLoaded && state.isEditing;
    final isDirty = state is ServiceFeeLoaded && state.isDirty;

    if (isDirty && !await _confirmDiscard()) return;
    if (!mounted) return;
    if (isEditing) _bloc.add(const ServiceFeeCancelEditEvent());
    if (widget.embedded || !context.canPop()) return;
    context.pop();
  }

  Future<void> _showConflictDialog() async {
    if (_conflictDialogVisible) return;
    _conflictDialogVisible = true;

    final reload = await AppConfirmDialog.show(
      context,
      title: t('serviceFeeStaleTitle'),
      message: t('serviceFeeStaleDesc'),
      confirmText: t('serviceFeeReload'),
      cancelText: t('cancel'),
    );

    _conflictDialogVisible = false;
    if (!mounted || reload != true) return;
    _reload();
  }

  void _onStateChanged(BuildContext context, ServiceFeeState state) {
    if (state is ServiceFeeFailure) {
      AppNotification.showError(context, state.message);
      return;
    }
    if (state is! ServiceFeeLoaded) return;

    if (state is ServiceFeeSaved) {
      AppNotification.showSuccess(context, t('serviceFeeSaved'));
    }
    if (state.errorMessage != null) {
      AppNotification.showError(context, state.errorMessage!);
    }
    if (state.hasConflict) _showConflictDialog();

    if (state.fieldErrors.isNotEmpty) {
      final firstIndex = state.fieldErrors.keys.reduce((a, b) => a < b ? a : b);
      if (firstIndex < state.drafts.length) {
        _scrollToDraft(state.drafts[firstIndex].key);
      }
    }
  }

  void _change(
    String key, {
    String? name,
    ServiceFeeChargeType? chargeType,
    String? unit,
    String? priceText,
    bool? isActive,
  }) {
    _bloc.add(
      ServiceFeeDraftChangedEvent(
        key,
        name: name,
        chargeType: chargeType,
        unit: unit,
        priceText: priceText,
        isActive: isActive,
      ),
    );
  }

  Widget _buildHeader(ServiceFeeLoaded? loaded) {
    final isEditing = loaded?.isEditing ?? false;
    final count = loaded == null
        ? 0
        : (isEditing
              ? loaded.drafts.where((draft) => !draft.deleted).length
              : loaded.fees.length);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              t('serviceFeeCount', {'count': count.toString()}),
              style: const TextStyle(
                fontSize: FontSizes.standard,
                fontWeight: FontWeight.bold,
                color: DefaultColors.primary,
              ),
            ),
          ),
          if (loaded != null && !isEditing)
            PermissionGate(
              permission: Perm.serviceFeeEdit,
              child: SizedBox(
                width: 140,
                child: AppButton(
                  text: t('serviceFeeEdit'),
                  height: 42,
                  fontSize: FontSizes.small + 1,
                  onPressed: () => _bloc.add(const ServiceFeeEnterEditEvent()),
                ),
              ),
            )
          else if (isEditing) ...[
            SizedBox(
              width: 84,
              child: AppButton(
                text: t('serviceFeeCancel'),
                type: AppButtonType.outline,
                height: 42,
                fontSize: FontSizes.small + 1,
                onPressed: loaded!.isSaving ? null : _cancelEdit,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 110,
              child: AppButton(
                text: t('serviceFeeConfirm'),
                height: 42,
                fontSize: FontSizes.small + 1,
                onPressed: loaded.isSaving
                    ? null
                    : () => _bloc.add(const ServiceFeeConfirmEvent()),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStaleBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: AppBanner(
        type: AppBannerType.warning,
        title: t('serviceFeeStaleTitle'),
        message: t('serviceFeeStaleDesc'),
        actionText: t('serviceFeeReload'),
        onAction: _reload,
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

  Widget _buildViewBody(ServiceFeeLoaded loaded) {
    if (loaded.fees.isEmpty) {
      return AppEmptyState(
        icon: Icons.receipt_long_outlined,
        title: t('serviceFeeEmptyTitle'),
        subtitle: t('serviceFeeEmptySubtitle'),
      );
    }

    return RefreshIndicator(
      onRefresh: () async => _reload(),
      color: DefaultColors.primary,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        itemCount: loaded.fees.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final fee = loaded.fees[index];
          return ServiceFeeCard(
            key: _cardKey(fee.id),
            draft: ServiceFeeDraft.fromModel(fee),
            revision: loaded.revision,
            historyCount: fee.historyCount,
            onHistory: () => ServiceFeeHistorySheet.show(
              context,
              workspaceId: widget.workspaceId,
              serviceFeeId: fee.id,
              feeName: fee.name,
            ),
          );
        },
      ),
    );
  }

  Widget _buildEditBody(ServiceFeeLoaded loaded) {
    final drafts = loaded.drafts;
    final canAdd = drafts.length < maxServiceFeesPerWorkspace;

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      itemCount: drafts.length + 1,
      itemBuilder: (context, index) {
        if (index == drafts.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 24),
            child: AppButton(
              text: t('serviceFeeAdd'),
              type: AppButtonType.outline,
              icon: const Icon(Icons.add),
              onPressed: canAdd
                  ? () => _bloc.add(const ServiceFeeAddCardEvent())
                  : null,
            ),
          );
        }

        final draft = drafts[index];
        // Vẫn giữ chỗ trong danh sách để index khớp với `fees[index]` server trả lỗi.
        if (draft.deleted) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ServiceFeeCard(
            key: _cardKey(draft.key),
            draft: draft,
            revision: loaded.revision,
            isEditing: true,
            errorText: loaded.fieldErrors[index],
            onNameChanged: (value) => _change(draft.key, name: value),
            onChargeTypeChanged: (value) =>
                _change(draft.key, chargeType: value),
            onUnitChanged: (value) => _change(draft.key, unit: value),
            onPriceChanged: (value) => _change(draft.key, priceText: value),
            onActiveChanged: (value) => _change(draft.key, isActive: value),
            onDelete: () => _bloc.add(ServiceFeeRemoveCardEvent(draft.key)),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = BlocConsumer<ServiceFeeBloc, ServiceFeeState>(
      listener: _onStateChanged,
      builder: (context, state) {
        final loaded =
            state is ServiceFeeLoaded && state.workspaceId == widget.workspaceId
            ? state
            : null;

        Widget body;
        if (state is ServiceFeeFailure) {
          body = _buildErrorState(state.message);
        } else if (loaded == null) {
          body = const Center(
            child: CircularProgressIndicator(color: DefaultColors.primary),
          );
        } else {
          body = loaded.isEditing
              ? _buildEditBody(loaded)
              : _buildViewBody(loaded);
        }

        return PopScope(
          canPop: !(loaded?.isDirty ?? false),
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _onPopInvoked();
          },
          child: LoadingOverlay(
            isLoading: loaded?.isSaving ?? false,
            child: Column(
              children: [
                _buildHeader(loaded),
                if (loaded != null && loaded.isEditing && loaded.isStale)
                  _buildStaleBanner(),
                Expanded(child: body),
              ],
            ),
          ),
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
          onPressed: _onPopInvoked,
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
