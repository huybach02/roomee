import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/features/role/presentation/widgets/delete_role_dialog.dart';
import 'package:roomee/features/role/presentation/widgets/role_card.dart';

/// Danh sách vai trò của workspace, nhúng trong vùng nội dung của `LandlordScreen`.
class ListRoleScreen extends StatefulWidget {
  final String workspaceId;

  /// Mở danh sách nhân sự (nút "Xem nhân sự" sau khi xoá vai trò làm nhân sự mất vai trò chính).
  final VoidCallback? onViewStaffs;

  const ListRoleScreen({
    super.key,
    required this.workspaceId,
    this.onViewStaffs,
  });

  @override
  State<ListRoleScreen> createState() => _ListRoleScreenState();
}

class _ListRoleScreenState extends State<ListRoleScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounce;
  String _search = '';

  String _deletingRoleName = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadRoles();
    });
  }

  @override
  void didUpdateWidget(covariant ListRoleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspaceId != widget.workspaceId) {
      _searchController.clear();
      _search = '';
      _loadRoles();
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent - position.pixels <= 200) {
      context.read<RoleBloc>().add(
        RoleLoadMoreEvent(
          workspaceId: widget.workspaceId,
          queryParameters: _buildQueryParams(),
        ),
      );
    }
  }

  Map<String, dynamic> _buildQueryParams() {
    return {if (_search.isNotEmpty) 'search': _search};
  }

  void _loadRoles() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    context.read<RoleBloc>().add(
      RoleLoadEvent(
        workspaceId: widget.workspaceId,
        queryParameters: _buildQueryParams(),
      ),
    );
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      _search = value.trim();
      _loadRoles();
    });
  }

  Future<void> _openForm([RoleModel? role]) async {
    final result = await context.push<bool>(
      AppRoutes.roleForm,
      extra: {'workspaceId': widget.workspaceId, 'role': role},
    );
    if (result == true && mounted) {
      _loadRoles();
    }
  }

  Future<void> _openDetail(RoleModel role) async {
    final result = await context.push<Object>(
      AppRoutes.roleDetail,
      extra: {'workspaceId': widget.workspaceId, 'role': role},
    );
    if (!mounted || result == null) return;
    if (result is RoleDeleteResultModel) {
      DeleteRoleDialog.showResult(
        context,
        result,
        onViewStaffs: widget.onViewStaffs,
      );
    }
    _loadRoles();
  }

  void _handleDelete(RoleModel role) {
    _deletingRoleName = role.name;
    DeleteRoleDialog.request(
      context,
      workspaceId: widget.workspaceId,
      role: role,
    );
  }

  Widget _buildHeader(RoleLoaded? loaded) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t('roleTotal', {'count': (loaded?.total ?? 0).toString()}),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 148,
                child: AppButton(
                  text: t('createRole'),
                  height: 42,
                  fontSize: FontSizes.small + 1,
                  onPressed: _openForm,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _searchController,
            hintText: t('roleSearchHint'),
            textInputAction: TextInputAction.search,
            onChanged: _onSearchChanged,
            prefixIcon: const Icon(
              Icons.search,
              color: DefaultColors.textSecondary,
            ),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: DefaultColors.textSecondary,
                      size: 20,
                    ),
                    onPressed: () {
                      _searchController.clear();
                      _search = '';
                      setState(() {});
                      _loadRoles();
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return AppEmptyState(
      icon: Icons.admin_panel_settings_outlined,
      title: t('roleEmptyTitle'),
      subtitle: t('roleEmptySubtitle'),
      action: SizedBox(
        width: 190,
        child: AppButton(text: t('createRole'), onPressed: _openForm),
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
          onPressed: _loadRoles,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<RoleBloc, RoleState>(
      listener: (context, state) {
        if (state is RoleDeleteSuccess &&
            state.workspaceId == widget.workspaceId) {
          DeleteRoleDialog.showResult(
            context,
            state.result,
            onViewStaffs: widget.onViewStaffs,
          );
          _loadRoles();
        } else if (state is RoleDeleteInUse &&
            state.workspaceId == widget.workspaceId) {
          DeleteRoleDialog.confirmForce(
            context,
            state: state,
            roleName: _deletingRoleName,
          );
        } else if (state is RoleFailure) {
          AppNotification.showError(context, state.message);
        }
      },
      builder: (context, state) {
        final loaded =
            state is RoleLoaded && state.workspaceId == widget.workspaceId
            ? state
            : null;

        Widget body;
        if (state is RoleFailure) {
          body = _buildErrorState(state.message);
        } else if (loaded == null) {
          body = const Center(
            child: CircularProgressIndicator(color: DefaultColors.primary),
          );
        } else if (loaded.roles.isEmpty) {
          body = _buildEmptyState();
        } else {
          body = RefreshIndicator(
            onRefresh: () async => _loadRoles(),
            color: DefaultColors.primary,
            child: ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: loaded.roles.length + (loaded.isLoadingMore ? 1 : 0),
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                if (index >= loaded.roles.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: DefaultColors.primary,
                        ),
                      ),
                    ),
                  );
                }
                final role = loaded.roles[index];
                return RoleCard(
                  role: role,
                  onTap: () => _openDetail(role),
                  onEdit: () => _openForm(role),
                  onDelete: () => _handleDelete(role),
                );
              },
            ),
          );
        }

        return Column(
          children: [
            _buildHeader(loaded),
            Expanded(child: body),
          ],
        );
      },
    );
  }
}
