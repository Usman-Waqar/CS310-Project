import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Answers every request with [body] and records what the app really sent.
class FakeServer implements HttpClientAdapter {
  int status = 200;
  Object? body = const <String, dynamic>{};

  /// Runs after a request was received and before it is answered.
  Future<void> Function()? onRequest;

  late RequestOptions request;
  String sentText = '';

  Map<String, dynamic> get sentJson =>
      jsonDecode(sentText) as Map<String, dynamic>;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    final bytes = <int>[];
    if (requestStream != null) await requestStream.forEach(bytes.addAll);
    sentText = utf8.decode(bytes, allowMalformed: true);
    await onRequest?.call();
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
