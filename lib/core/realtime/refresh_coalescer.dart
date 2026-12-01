import 'dart:async';

/// Gom các tín hiệu làm mới theo tài nguyên trong cửa sổ [window].
/// Đảm bảo tối đa 1 request đang chạy + 1 request chờ, không bị "chết đói".
class RefreshCoalescer {
  RefreshCoalescer(
    this._fetch, {
    this.window = const Duration(milliseconds: 500),
  });

  final Future<void> Function() _fetch;
  final Duration window;

  Timer? _timer;
  bool _scheduled = false;
  bool _inFlight = false;
  bool _dirty = false;
  bool _disposed = false;

  void trigger() {
    if (_disposed) return;
    if (_inFlight) {
      _dirty = true;
      return;
    }
    if (_scheduled) return;
    _scheduled = true;
    _timer = Timer(window, _run);
  }

  Future<void> _run() async {
    if (_disposed) return;
    _scheduled = false;
    _timer = null;
    _inFlight = true;
    try {
      await _fetch();
    } finally {
      _inFlight = false;
      if (!_disposed && _dirty) {
        _dirty = false;
        trigger();
      }
    }
  }

  void dispose() {
    _disposed = true;
    _scheduled = false;
    _dirty = false;
    _timer?.cancel();
    _timer = null;
  }
}
