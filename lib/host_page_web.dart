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

@JS('window.parent.postMessage')
external void _postToParent(String message, String targetOrigin);

/// Any page may embed the widget and the message says nothing private, so it goes to whichever is there.
void tellHostPage(String message) => _postToParent(message, '*');
