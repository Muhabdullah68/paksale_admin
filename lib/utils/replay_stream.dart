import 'dart:async';

/// Lets several widgets share one source stream, whenever they start listening.
///
/// A plain broadcast stream (which Firestore returns) gives a late listener
/// nothing until the next change, leaving that widget on its loading spinner.
/// This one hands over the latest value first. The source is closed when the
/// last listener leaves and opened again for the next one.
class ReplayStream<T> {
  ReplayStream(this._open);

  final Stream<T> Function() _open;
  final Set<MultiStreamController<T>> _listeners = {};
  StreamSubscription<T>? _source;
  bool _hasValue = false;
  T? _value;

  late final Stream<T> stream = Stream<T>.multi(_onListen, isBroadcast: true);

  void _onListen(MultiStreamController<T> listener) {
    if (_hasValue) listener.add(_value as T);
    _listeners.add(listener);
    listener.onCancel = () => _onCancel(listener);
    _source ??= _open().listen(
      (value) {
        _hasValue = true;
        _value = value;
        for (final l in _listeners.toList()) {
          l.add(value);
        }
      },
      onError: (Object error, StackTrace stack) {
        for (final l in _listeners.toList()) {
          l.addError(error, stack);
        }
      },
    );
  }

  void _onCancel(MultiStreamController<T> listener) {
    _listeners.remove(listener);
    if (_listeners.isNotEmpty) return;
    _source?.cancel();
    _source = null;
    _hasValue = false;
    _value = null;
  }
}
