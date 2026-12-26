import 'dart:js_interop';

@JS('window.addEventListener')
external void _addEventListener(String type, JSFunction listener);

@JS()
@staticInterop
class _MessageEvent {}

extension on _MessageEvent {
  external JSAny? get data;
}

/// Hands over every text message sent to this window with `postMessage`.
void onHostMessage(void Function(String message) handle) {
  _addEventListener(
    'message',
    ((_MessageEvent event) {
      final data = event.data;
      if (data.typeofEquals('string')) handle((data as JSString).toDart);
    }).toJS,
  );
}
