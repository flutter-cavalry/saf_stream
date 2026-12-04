import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_stream/saf_stream_method_channel.dart';
import 'package:saf_stream/saf_stream_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('saf_stream');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final originalPlatform = SafStreamPlatform.instance;
  var bytes = Uint8List(0);
  var position = 0;
  var closed = false;
  var failOpen = false;
  var failClose = false;

  setUp(() {
    SafStreamPlatform.instance = MethodChannelSafStream();
    bytes = Uint8List.fromList([0, 128, 255, 4, 5]);
    position = 0;
    closed = false;
    failOpen = false;
    failClose = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      final arguments = call.arguments as Map<Object?, Object?>;
      switch (call.method) {
        case 'openRandomAccessSource':
          expect(arguments['fileUri'], 'content://test/document');
          if (failOpen) {
            throw PlatformException(code: 'RandomAccessError');
          }
          return 'session';
        case 'randomAccessLength':
          return bytes.length;
        case 'randomAccessPosition':
          return position;
        case 'randomAccessSeek':
          position = arguments['position']! as int;
          return true;
        case 'randomAccessRead':
          final count = arguments['count']! as int;
          // Simulate a provider returning short reads.
          final end = (position + count.clamp(0, 2)).clamp(0, bytes.length);
          final result = Uint8List.sublistView(bytes, position, end);
          position = end;
          return result;
        case 'closeRandomAccessSource':
          if (failClose) {
            throw PlatformException(code: 'close_failed');
          }
          closed = true;
          return true;
        default:
          throw StateError('Unexpected method ${call.method}');
      }
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    SafStreamPlatform.instance = originalPlatform;
  });

  test('reads, seeks and respects source boundaries', () async {
    final source = await SafStream().readRandomAccessSource(
      'content://test/document',
    );
    expect(await source.seekable(), isTrue);
    expect(await source.length(), 5);
    expect(await source.readByte(), 0);
    expect(await source.mustRead(3), [128, 255, 4]);
    expect(await source.position(), 4);
    expect(await source.read(4), [5]);
    expect(await source.readByte(), -1);
    expect(await source.trySeek(6), isFalse);
    expect(await source.position(), 5);
    await source.mustSeek(1);
    final buffer = List<int>.filled(5, 0);
    expect(await source.readInto(buffer, 1, 3), 3);
    expect(buffer, [0, 128, 255, 4, 0]);
    await source.mustSeek(0);
    expect(await source.skip(2), 2);
    expect(await source.readToEnd(), [255, 4, 5]);
    await source.close();
    expect(closed, isTrue);
    await source.close();
    await expectLater(source.read(0), throwsStateError);
  });

  test('propagates unsupported provider and close errors', () async {
    failOpen = true;
    await expectLater(
      SafStream().readRandomAccessSource('content://test/document'),
      throwsA(isA<PlatformException>()),
    );
    failOpen = false;
    final source = await SafStream().readRandomAccessSource(
      'content://test/document',
    );
    failClose = true;
    await expectLater(source.close(), throwsA(isA<PlatformException>()));
    failClose = false;
    await source.close();
    expect(closed, isTrue);
  });

  test('rejects invalid counts and exact reads beyond EOF', () async {
    final source = await SafStream().readRandomAccessSource(
      'content://test/document',
    );
    await expectLater(source.read(-1), throwsRangeError);
    await expectLater(
      source.readInto(List<int>.filled(2, 0), 1, 2),
      throwsRangeError,
    );
    await expectLater(source.mustRead(6), throwsException);
    await expectLater(source.mustSeek(6), throwsRangeError);
    await source.close();
  });
}
