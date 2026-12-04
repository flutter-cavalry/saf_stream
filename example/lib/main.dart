import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_stream/saf_stream_platform_interface.dart';
import 'package:saf_util/saf_util.dart';
import 'package:tmp_path/tmp_path.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _safUtil = SafUtil();
  final _safStreamPlugin = SafStream();
  List<SafDocumentFile> _files = [];
  String? _treeUri;
  String _output = '';
  int _session = 0;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Plugin example app'),
        ),
        body: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(10),
            child: _treeUri == null
                ? OutlinedButton(
                    onPressed: _selectFolder,
                    child: const Text('Select a folder'))
                : Column(
                    children: [
                      Text(_output),
                      const SizedBox(height: 10),
                      OutlinedButton(
                          onPressed: _reload, child: const Text('Reload')),
                      OutlinedButton(
                          onPressed: () => _writeFile(null, false),
                          child: const Text('Write a new random file')),
                      OutlinedButton(
                          onPressed: () => _writeFile('1.txt', false),
                          child: const Text('Write 1.txt')),
                      OutlinedButton(
                          onPressed: () => _writeFile('1.txt', true),
                          child: const Text('Write 1.txt (overwrite)')),
                      OutlinedButton(
                          onPressed: () =>
                              _writeFile('1.txt', false, append: true),
                          child: const Text('Write 1.txt (append)')),
                      OutlinedButton(
                          onPressed: () => _pasteLocalFile(false),
                          child: const Text(
                              'Write a.bin from local file (pasteLocalFile)')),
                      OutlinedButton(
                          onPressed: () => _pasteLocalFile(true),
                          child: const Text(
                              'Write a.bin from local file (pasteLocalFile) (overwrite)')),
                      OutlinedButton(
                          onPressed: () => _pasteLocalFile(false, append: true),
                          child: const Text(
                              'Write a.bin from local file (pasteLocalFile) (append)')),
                      OutlinedButton(
                          onPressed: () => _writeFileBytes(false),
                          child: const Text('Write a.bin bytes')),
                      OutlinedButton(
                          onPressed: () => _writeFileBytes(true),
                          child: const Text('Write a.bin bytes (overwrite)')),
                      OutlinedButton(
                          onPressed: () => _writeFileBytes(false, append: true),
                          child: const Text('Write a.bin bytes (append)')),
                      OutlinedButton(
                          onPressed: () => _writeFileUriBytes(),
                          child: const Text('Write a.bin bytes (URI)')),
                      OutlinedButton(
                          onPressed: () => _writeFileUriBytes(append: true),
                          child: const Text('Write a.bin bytes (URI, append)')),
                      OutlinedButton(
                          onPressed: () => _writeFileUriBytes(withStream: true),
                          child: const Text(
                              'Write a.bin bytes (URI, startWriteFileUriStream)')),
                      OutlinedButton(
                          onPressed: () => _writeFileUriBytes(
                              withStream: true, append: true),
                          child: const Text(
                              'Write a.bin bytes (URI, startWriteFileUriStream, append)')),
                      ...(_files.where((f) => !f.isDir == true).map((f) =>
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey)),
                            child: Column(
                              spacing: 10,
                              children: [
                                Text(f.name),
                                OutlinedButton(
                                    onPressed: () => _readFileStream(f.uri),
                                    child: const Text('Read stream')),
                                OutlinedButton(
                                    onPressed: () => _readFileBytes(f.uri),
                                    child: const Text('Read bytes')),
                                OutlinedButton(
                                    onPressed: () =>
                                        _readFileBytes(f.uri, start: 10),
                                    child: const Text(
                                        'Read bytes (skip first 10 bytes)')),
                                OutlinedButton(
                                    onPressed: () =>
                                        _readCustomFileStream(f.uri),
                                    child: const Text('Read custom stream')),
                                OutlinedButton(
                                    onPressed: () =>
                                        _readRandomAccessSource(f.uri),
                                    child: const Text(
                                        'Read random access source')),
                                OutlinedButton(
                                    onPressed: () => _copyToLocalFile(f.uri),
                                    child: const Text('Copy to local file')),
                              ],
                            ),
                          ))),
                      const SizedBox(width: 10),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _reload() async {
    try {
      if (_treeUri == null) {
        return;
      }
      final files = await _safUtil.list(_treeUri!);
      setState(() {
        _files = files;
        _output = '';
      });
    } catch (err) {
      setState(() {
        _output = err.toString();
      });
    }
  }

  Future<void> _selectFolder() async {
    try {
      final dirDF = await _safUtil.pickDirectory();
      if (dirDF == null) {
        return;
      }
      _treeUri = dirDF.uri;
      await _reload();
    } catch (err) {
      setState(() {
        _output = err.toString();
      });
    }
  }

  Future<void> _readFileStream(String uri) async {
    try {
      _clearOutput();
      final session = ++_session;
      await for (final bytes in await _safStreamPlugin.readFileStream(uri,
          bufferSize: 500 * 1024)) {
        setState(() {
          _output += '$session - <Bytes:${bytes.length}>\n';
        });
      }
      setState(() {
        _output += '$session - <Done>\n';
      });
    } catch (err) {
      setState(() {
        _output = err.toString();
      });
    }
  }

  Future<void> _readCustomFileStream(String uri) async {
    try {
      _clearOutput();
      final session = await _safStreamPlugin.startReadCustomFileStream(uri,
          bufferSize: 500 * 1024);
      Uint8List? chunk;
      while ((chunk =
              await _safStreamPlugin.readCustomFileStreamChunk(session)) !=
          null) {
        setState(() {
          _output += '<Bytes:${chunk?.length}>\n';
        });
      }
      await _safStreamPlugin.endReadCustomFileStream(session);
    } catch (err) {
      setState(() {
        _output = err.toString();
      });
    }
  }

  Future<void> _readRandomAccessSource(String uri) async {
    try {
      _clearOutput();
      final source = await _safStreamPlugin.readRandomAccessSource(uri);
      try {
        final length = await source.length();
        final offset = length ~/ 2;
        await source.mustSeek(offset);
        final middle = await source.read(16);
        await source.mustSeek(0);
        final beginning = await source.read(16);
        if (!mounted) {
          return;
        }
        setState(() {
          _output = 'Length: $length bytes\n'
              'Bytes at offset $offset: $middle\n'
              'Bytes at offset 0: $beginning';
        });
      } finally {
        await source.close();
      }
    } catch (err) {
      if (!mounted) {
        return;
      }
      setState(() {
        _output = err.toString();
      });
    }
  }

  Future<void> _readFileBytes(String uri, {int? start}) async {
    try {
      _clearOutput();
      final bytes = await _safStreamPlugin.readFileBytes(uri, start: start);
      setState(() {
        _output += 'Read file bytes: ${bytes.lengthInBytes} \n';
      });
    } catch (err) {
      setState(() {
        _output = err.toString();
      });
    }
  }

  void _clearOutput() {
    setState(() {
      _output = '';
    });
  }

  Future<void> _copyToLocalFile(String uri) async {
    try {
      _clearOutput();
      final dest = tmpPath();
      await _safStreamPlugin.copyToLocalFile(uri, dest);
      final localContents = await File(dest).readAsBytes();
      setState(() {
        _output += 'Copy to local file: ${localContents.length} bytes';
      });
    } catch (err) {
      setState(() {
        _output = err.toString();
      });
    }
  }

  Future<void> _writeFile(String? fileName, bool overwrite,
      {bool? append}) async {
    try {
      _clearOutput();
      final treeUri = _treeUri;
      if (treeUri == null) {
        return;
      }
      final session = ++_session;
      fileName = fileName ?? DateTime.now().millisecondsSinceEpoch.toString();

      final info = await _safStreamPlugin.startWriteStream(
        treeUri,
        fileName,
        'text/plain',
        overwrite: overwrite,
        append: append,
      );
      setState(() {
        _output += '$session - <Writing file $info>\n';
      });
      for (var i = 0; i < 3; i++) {
        setState(() {
          _output += '$session - <Writing chunk ${i + 1}>\n';
        });
        await _safStreamPlugin.writeChunk(
            info.session, utf8.encode(i.toString()));
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      await _safStreamPlugin.endWriteStream(info.session);
      setState(() {
        _output += '$session - <Finished writing $info>\n';
      });
    } catch (err) {
      setState(() {
        _output = err.toString();
      });
    }
  }

  Future<void> _pasteLocalFile(bool overwrite, {bool? append}) async {
    try {
      _clearOutput();
      final treeUri = _treeUri;
      if (treeUri == null) {
        return;
      }

      final localSrc = tmpPath();
      await File(localSrc).writeAsString('✅❌❤️⚒️😊😒');

      final info = await _safStreamPlugin.pasteLocalFile(
          localSrc, treeUri, 'a.bin', 'application/octet-stream',
          overwrite: overwrite, append: append);
      setState(() {
        _output = 'Created file: $info\n';
      });
    } catch (err) {
      setState(() {
        _output = err.toString();
      });
    }
  }

  Future<void> _writeFileBytes(bool overwrite, {bool? append}) async {
    try {
      _clearOutput();
      final treeUri = _treeUri;
      if (treeUri == null) {
        return;
      }

      final info = await _safStreamPlugin.writeFileBytes(
          treeUri,
          'a.bin',
          'application/octet-stream',
          Uint8List.fromList(utf8.encode('✅❌❤️⚒️😊😒')),
          overwrite: overwrite,
          append: append);
      setState(() {
        _output = 'Created file: $info\n';
      });
    } catch (err) {
      setState(() {
        _output = err.toString();
      });
    }
  }

  Future<void> _writeFileUriBytes({bool? append, bool? withStream}) async {
    try {
      _clearOutput();
      final treeUri = _treeUri;
      if (treeUri == null) {
        return;
      }

      final fileInfo = await _safStreamPlugin.writeFileBytes(treeUri,
          'test.txt', 'text/plain', Uint8List.fromList(utf8.encode('123')),
          overwrite: true);

      final SafNewFile info;
      if (withStream == true) {
        final streamInfo = await _safStreamPlugin
            .startWriteFileUriStream(fileInfo.uri.toString(), append: append);
        await _safStreamPlugin.writeChunk(streamInfo.session,
            Uint8List.fromList(utf8.encode('1: ✅❌❤️⚒️😊😒')));
        await _safStreamPlugin.writeChunk(streamInfo.session,
            Uint8List.fromList(utf8.encode('2: ✅❌❤️⚒️😊😒')));
        await _safStreamPlugin.endWriteStream(streamInfo.session);

        info = streamInfo.fileResult;
      } else {
        info = await _safStreamPlugin.writeFileUriBytes(fileInfo.uri.toString(),
            Uint8List.fromList(utf8.encode('✅❌❤️⚒️😊😒')),
            append: append);
      }

      final content = utf8
          .decode(await _safStreamPlugin.readFileBytes(info.uri.toString()));
      setState(() {
        _output = 'Created file: $info\nContent:\n$content';
      });
    } catch (err) {
      setState(() {
        _output = err.toString();
      });
    }
  }
}
