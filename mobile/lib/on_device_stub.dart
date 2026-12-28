Future<String> callOnDevice(
  String method,
  String path,
  String fields,
  List<int>? bytes,
) async =>
    throw UnsupportedError('On-device processing is web only.');
