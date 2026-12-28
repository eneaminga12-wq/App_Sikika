import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('sikikaOnDevice')
external JSFunction? get _bridge;

Future<String> callOnDevice(
  String method,
  String path,
  String fields,
  List<int>? bytes,
) async {
  for (var i = 0; _bridge == null && i < 100; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  final bridge = _bridge;
  if (bridge == null) {
    return '{"error":"The recognition module did not load. Reload the page."}';
  }
  final data = bytes == null
      ? null
      : (bytes is Uint8List ? bytes : Uint8List.fromList(bytes)).toJS;
  final result = bridge.callAsFunction(
    null,
    method.toJS,
    path.toJS,
    fields.toJS,
    data,
  ) as JSPromise<JSString>;
  return (await result.toDart).toDart;
}
