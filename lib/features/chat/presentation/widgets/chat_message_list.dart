import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';

/// Danh sách tin đảo ngược (tin mới nhất ở đáy), cuộn được tới một tin bất kỳ.
///
/// Các tin cao thấp khác nhau nên không tính trước được vị trí. Thay vào đó danh sách
/// được tách đôi tại một tin neo có vị trí 0; đổi tin neo là tới thẳng tin đó
/// mà không phải dựng các tin ở giữa.
class ChatMessageList extends StatefulWidget {
  /// Mới nhất trước.
  final List<String> ids;
  final IndexedWidgetBuilder itemBuilder;
  final bool isLoadingMore;
  final VoidCallback onLoadMore;

  const ChatMessageList({
    super.key,
    required this.ids,
    required this.itemBuilder,
    required this.isLoadingMore,
    required this.onLoadMore,
  });

  @override
  State<ChatMessageList> createState() => ChatMessageListState();
}

class ChatMessageListState extends State<ChatMessageList> {
  final ScrollController _controller = ScrollController();
  final GlobalKey _olderKey = GlobalKey();
  final GlobalKey _targetKey = GlobalKey();

  /// null là neo ở tin mới nhất.
  String? _anchorId;
  String? _targetId;
  bool _isHighlighted = false;
  bool _isJumping = false;
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  int get _anchorIndex {
    final id = _anchorId;
    return id == null ? 0 : widget.ids.indexOf(id).clamp(0, widget.ids.length);
  }

  void _onScroll() {
    if (_isJumping) return;
    // Phần còn lại phía sau là các tin cũ hơn.
    if (_controller.position.extentAfter <= 200) widget.onLoadMore();
    // Về tới đáy thì neo lại ở tin mới nhất, nhờ vậy tin mới đến sẽ tự hiện ra.
    if (_anchorId != null && _controller.position.extentBefore <= 0) {
      scrollToLatest();
    }
  }

  void scrollToLatest() {
    if (_anchorId != null) setState(() => _anchorId = null);
    if (_controller.hasClients) _controller.jumpTo(0);
  }

  /// Cuộn tới tin [id] (phải có trong danh sách) và làm nổi trong giây lát.
  Future<void> scrollTo(String id) async {
    if (_isJumping) return;
    _isJumping = true;
    _highlightTimer?.cancel();
    setState(() {
      _targetId = id;
      _isHighlighted = true;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && _targetKey.currentContext == null) await _moveAnchorTo(id);

    final target = mounted ? _targetKey.currentContext : null;
    if (target != null && target.mounted) {
      await Scrollable.ensureVisible(
        target,
        alignment: 0.5,
        duration: const Duration(milliseconds: 250),
      );
    }
    _isJumping = false;
    if (!mounted) return;
    _onScroll();
    _highlightTimer = Timer(const Duration(milliseconds: 1200), () {
      setState(() => _isHighlighted = false);
    });
  }

  Future<void> _moveAnchorTo(String id) async {
    var index = widget.ids.indexOf(id);
    while (mounted && index >= 0) {
      setState(() => _anchorId = index == 0 ? null : widget.ids[index]);
      _controller.jumpTo(0);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || index == 0) return;

      final older = _olderKey.currentContext?.findRenderObject();
      final extent = older is RenderSliver
          ? older.geometry?.scrollExtent ?? 0
          : 0;
      // Tin gần đầu lịch sử không đủ lấp màn hình: lùi neo để không hở khoảng trống.
      if (extent >= _controller.position.viewportDimension) return;
      index--;
    }
  }

  Widget _buildItem(BuildContext context, int index) {
    final item = widget.itemBuilder(context, index);
    if (widget.ids[index] != _targetId) return item;
    return AnimatedContainer(
      key: _targetKey,
      duration: const Duration(milliseconds: 300),
      color: _isHighlighted
          ? DefaultColors.secondary.withValues(alpha: 0.15)
          : DefaultColors.secondary.withValues(alpha: 0),
      child: item,
    );
  }

  @override
  Widget build(BuildContext context) {
    final anchor = _anchorIndex;
    final count = widget.ids.length;
    return Stack(
      children: [
        CustomScrollView(
          controller: _controller,
          reverse: true,
          center: _olderKey,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.only(bottom: anchor > 0 ? 8 : 0),
              sliver: SliverList.builder(
                itemCount: anchor,
                itemBuilder: (context, index) =>
                    _buildItem(context, anchor - 1 - index),
              ),
            ),
            SliverPadding(
              key: _olderKey,
              padding: EdgeInsets.only(top: 8, bottom: anchor > 0 ? 0 : 8),
              sliver: SliverList.builder(
                itemCount: count - anchor + (widget.isLoadingMore ? 1 : 0),
                itemBuilder: (context, index) => index < count - anchor
                    ? _buildItem(context, anchor + index)
                    : const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: DefaultColors.primary,
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
        if (_anchorId != null)
          Positioned(
            right: 12,
            bottom: 12,
            child: FloatingActionButton.small(
              heroTag: null,
              tooltip: t('chatScrollToLatest'),
              backgroundColor: DefaultColors.white,
              foregroundColor: DefaultColors.primary,
              onPressed: scrollToLatest,
              child: const Icon(Icons.keyboard_double_arrow_down_rounded),
            ),
          ),
      ],
    );
  }
}
