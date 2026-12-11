import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_color_picker.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/utils/function_helper.dart';

class WorkspaceSwitcherResult {
  final bool seeAll;
  final WorkspaceModel? workspace;

  const WorkspaceSwitcherResult._({required this.seeAll, this.workspace});

  const WorkspaceSwitcherResult.seeAll() : this._(seeAll: true);

  const WorkspaceSwitcherResult.selected(WorkspaceModel ws)
    : this._(seeAll: false, workspace: ws);
}

class WorkspaceSwitcherSheet extends StatefulWidget {
  const WorkspaceSwitcherSheet({super.key});

  static Future<WorkspaceSwitcherResult?> show(BuildContext context) {
    final cubit = context.read<ActiveWorkspaceCubit>();
    if (cubit.state.workspaces.isEmpty && !cubit.state.isLoading) {
      cubit.loadWorkspaces();
    }

    return showModalBottomSheet<WorkspaceSwitcherResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DefaultColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: const WorkspaceSwitcherSheet(),
      ),
    );
  }

  @override
  State<WorkspaceSwitcherSheet> createState() => _WorkspaceSwitcherSheetState();
}

class _WorkspaceSwitcherSheetState extends State<WorkspaceSwitcherSheet> {
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _activeItemKey = GlobalKey();
  ScrollController? _sheetScrollController;
  bool _hasAutoScrolled = false;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _scrollToActiveItem(int activeIndex) async {
    _hasAutoScrolled = true;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    final controller = _sheetScrollController;
    if (_activeItemKey.currentContext == null &&
        controller != null &&
        controller.hasClients) {
      const estimatedItemHeight = 76.0;
      final offset = ((activeIndex * estimatedItemHeight) - 60.0).clamp(
        0.0,
        controller.position.maxScrollExtent,
      );
      controller.jumpTo(offset);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }

    final itemCtx = _activeItemKey.currentContext;
    if (itemCtx != null && itemCtx.mounted) {
      await Scrollable.ensureVisible(
        itemCtx,
        alignment: 0.25,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  List<WorkspaceModel> _filterWorkspaces(List<WorkspaceModel> list) {
    final normalized = FunctionHelper.stripDiacritics(_query)
        .toLowerCase()
        .trim();
    if (normalized.isEmpty) return list;

    return list.where((ws) {
      final name = FunctionHelper.stripDiacritics(ws.name).toLowerCase();
      final code = ws.code.toLowerCase();
      final address = FunctionHelper.stripDiacritics(ws.address).toLowerCase();
      return name.contains(normalized) ||
          code.contains(normalized) ||
          address.contains(normalized);
    }).toList();
  }

  Widget _buildSeeAllTile(BuildContext context) {
    return Material(
      color: DefaultColors.primary.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () =>
            Navigator.of(context).pop(const WorkspaceSwitcherResult.seeAll()),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: DefaultColors.primary.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            children: [
              const AppAvatar(
                icon: Icons.grid_view_rounded,
                color: DefaultColors.primary,
                size: 42,
                iconSize: 22,
                borderRadius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('workspaceSeeAllOption'),
                      style: const TextStyle(
                        fontSize: FontSizes.standardUp,
                        fontWeight: FontWeight.bold,
                        color: DefaultColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t('workspaceSeeAllSubtitle'),
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: DefaultColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  DateTime? _temporaryUntil(BuildContext context, String workspaceId) {
    try {
      return context
          .read<PermissionCubit>()
          .state
          .byWorkspace[workspaceId]
          ?.temporaryUntil;
    } on ProviderNotFoundException {
      return null;
    }
  }

  Widget _buildWorkspaceTile(
    BuildContext context,
    WorkspaceModel ws,
    bool isSelected,
  ) {
    final accentColor = AppColorPicker.parseHex(ws.color);
    final temporaryUntil = _temporaryUntil(context, ws.id);

    return Material(
      key: isSelected ? _activeItemKey : null,
      color: isSelected
          ? accentColor.withValues(alpha: 0.07)
          : DefaultColors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () =>
            Navigator.of(context).pop(WorkspaceSwitcherResult.selected(ws)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? accentColor.withValues(alpha: 0.6)
                  : DefaultColors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              AppAvatar(
                iconKey: ws.icon,
                colorHex: ws.color,
                fallbackIcon: ws.type.defaultIcon,
                size: 42,
                iconSize: 22,
                borderRadius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ws.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FontSizes.standard,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: DefaultColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (ws.code.isNotEmpty)
                          AppBadge(
                            text: ws.code,
                            colorHex: ws.color,
                            uppercase: true,
                          ),
                        if (!ws.isActive)
                          AppBadge(
                            text: t('workspaceStatusInactive'),
                            color: DefaultColors.danger,
                            fontSize: FontSizes.small - 2,
                          ),
                        if (temporaryUntil != null)
                          AppBadge(
                            text: t('temporaryUntil', {
                              'date': FunctionHelper.formatDate(
                                temporaryUntil.toLocal(),
                                pattern: 'dd/MM',
                              ),
                            }),
                            color: DefaultColors.secondary,
                            fontSize: FontSizes.small - 2,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_circle_rounded, color: accentColor, size: 22),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        _sheetScrollController = scrollController;
        return Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: DefaultColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t('workspaceSwitcherTitle'),
                        style: const TextStyle(
                          fontSize: FontSizes.medium,
                          fontWeight: FontWeight.bold,
                          color: DefaultColors.primary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: DefaultColors.textSecondary,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: AppTextField(
                  controller: _searchController,
                  hintText: t('searchWorkspaceHint'),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: DefaultColors.textSecondary,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.clear_rounded,
                            size: 18,
                            color: DefaultColors.textSecondary,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _query = '';
                            });
                          },
                        )
                      : null,
                  onChanged: (val) {
                    setState(() {
                      _query = val;
                    });
                  },
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _buildSeeAllTile(context),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: BlocBuilder<ActiveWorkspaceCubit, ActiveWorkspaceState>(
                  builder: (context, state) {
                    if (state.isLoading && state.workspaces.isEmpty) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: DefaultColors.primary,
                        ),
                      );
                    }

                    if (state.errorMessage != null &&
                        state.workspaces.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              state.errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: DefaultColors.textSecondary,
                                fontSize: FontSizes.standard,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: 140,
                              child: AppButton(
                                text: t('retry'),
                                type: AppButtonType.outline,
                                onPressed: () => context
                                    .read<ActiveWorkspaceCubit>()
                                    .loadWorkspaces(),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    final filtered = _filterWorkspaces(state.workspaces);
                    if (!_hasAutoScrolled &&
                        _query.isEmpty &&
                        state.activeWorkspace != null) {
                      final activeIndex = filtered.indexWhere(
                        (w) => w.id == state.activeWorkspace!.id,
                      );
                      if (activeIndex >= 0) {
                        _scrollToActiveItem(activeIndex);
                      }
                    }
                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          state.workspaces.isEmpty
                              ? t('workspaceEmpty')
                              : t('fields.noOptions'),
                          style: const TextStyle(
                            color: DefaultColors.textSecondary,
                            fontSize: FontSizes.standard,
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final ws = filtered[index];
                        final isSelected = ws.id == state.activeWorkspace?.id;
                        return _buildWorkspaceTile(context, ws, isSelected);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
