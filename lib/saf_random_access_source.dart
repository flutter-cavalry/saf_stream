import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:random_access_source/random_access_source.dart';

class SafRandomAccessSource extends RandomAccessSource {
  SafRandomAccessSource(this._channel, this._session);

  final MethodChannel _channel;
  final String _session;
  bool _closed = false;
  static const _chunkSize = 1024 * 1024;

  Future<T> _invoke<T>(String method, [Map<String, Object>? arguments]) async {
    if (_closed) {
      throw StateError('Random access source is closed');
    }
    final result = await _channel.invokeMethod<T>(method, {
      'session': _session,
      ...?arguments,
    });
    if (result == null) {
      throw StateError('Unexpected empty response from $method');
    }
    return result;
  }

  @override
  Future<int> length() => _invoke<int>('randomAccessLength');

  @override
  Future<int> position() => _invoke<int>('randomAccessPosition');

  @override
  Future<bool> seekable() async => true;

  @override
  Future<void> seekCore(int position) async {
    await _invoke<bool>('randomAccessSeek', {'position': position});
  }

  @override
  Future<Uint8List> read(int count) async {
    RangeError.checkNotNegative(count, 'count');
    if (_closed) {
      throw StateError('Random access source is closed');
    }
    final result = BytesBuilder(copy: false);
    var remaining = count;
    while (remaining > 0) {
      final size = remaining < _chunkSize ? remaining : _chunkSize;
      final chunk = await _invoke<Uint8List>('randomAccessRead', {
        'count': size,
      });
      if (chunk.isEmpty) {
        break;
      }
      result.add(chunk);
      remaining -= chunk.length;
    }
    return result.takeBytes();
  }

  @override
  Future<int> readByte() async {
    final bytes = await read(1);
    return bytes.isEmpty ? -1 : bytes[0];
  }

  @override
  Future<int> readInto(List<int> buffer, int offset, int count) async {
    RangeError.checkValidRange(offset, offset + count, buffer.length);
    final bytes = await read(count);
    buffer.setRange(offset, offset + bytes.length, bytes);
    return bytes.length;
  }

  @override
  Future<Uint8List> readToEnd() async {
    final remaining = (await length()) - (await position());
    return read(remaining > 0 ? remaining : 0);
  }

  @override
  Future<void> close() async {
    if (_closed) {
      return;
    }
    await _invoke<bool>('closeRandomAccessSource');
    _closed = true;
  }
}
