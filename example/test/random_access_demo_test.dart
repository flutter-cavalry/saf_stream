import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saf_stream_example/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const utilChannel = MethodChannel('saf_util');
  const streamChannel = MethodChannel('saf_stream');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  var bytes = Uint8List(0);
  var position = 0;
  var closed = false;
  var failRead = false;

  setUp(() {
    bytes = Uint8List.fromList([1, 2, 3, 4]);
    position = 0;
    closed = false;
    failRead = false;
    messenger.setMockMethodCallHandler(utilChannel, (call) async {
      switch (call.method) {
        case 'pickDirectory':
          return {'uri': 'content://folder', 'name': 'folder', 'isDir': true};
        case 'list':
          return [
            {'uri': 'content://file', 'name': 'file.bin', 'isDir': false},
          ];
        default:
          throw StateError('Unexpected method ${call.method}');
      }
    });
    messenger.setMockMethodCallHandler(streamChannel, (call) async {
      final arguments = call.arguments as Map<Object?, Object?>;
      switch (call.method) {
        case 'openRandomAccessSource':
          expect(arguments['fileUri'], 'content://file');
          return 'session';
        case 'randomAccessLength':
          return bytes.length;
        case 'randomAccessSeek':
          position = arguments['position']! as int;
          return true;
        case 'randomAccessRead':
          if (failRead) {
            throw PlatformException(
                code: 'read_failed', message: 'read failed');
          }
          final count = arguments['count']! as int;
          final end = (position + count).clamp(0, bytes.length);
          final result = Uint8List.sublistView(bytes, position, end);
          position = end;
          return result;
        case 'closeRandomAccessSource':
          closed = true;
          return true;
        default:
          throw StateError('Unexpected method ${call.method}');
      }
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(utilChannel, null);
    messenger.setMockMethodCallHandler(streamChannel, null);
  });

  Future<void> openFile(WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Select a folder'));
    await tester.pumpAndSettle();
    final button = find.text('Read random access source');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('reads from the middle and then the beginning', (tester) async {
    await openFile(tester);

    expect(
      find.text('Length: 4 bytes\n'
          'Bytes at offset 2: [3, 4]\n'
          'Bytes at offset 0: [1, 2, 3, 4]'),
      findsOneWidget,
    );
    expect(closed, isTrue);
  });

  testWidgets('reports read failures and closes the source', (tester) async {
    failRead = true;
    await openFile(tester);

    expect(find.textContaining('read failed'), findsOneWidget);
    expect(closed, isTrue);
  });

  testWidgets('handles an empty source', (tester) async {
    bytes = Uint8List(0);
    await openFile(tester);

    expect(
      find.text('Length: 0 bytes\n'
          'Bytes at offset 0: []\n'
          'Bytes at offset 0: []'),
      findsOneWidget,
    );
    expect(closed, isTrue);
  });
}
