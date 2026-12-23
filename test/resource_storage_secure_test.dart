import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resource_storage/resource_storage.dart';
import 'package:resource_storage_secure/resource_storage_secure.dart';

class _User {
  const _User(this.id, this.name);

  factory _User.fromJson(dynamic json) =>
      _User(json['id'] as int, json['name'] as String);

  final int id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  @override
  bool operator ==(Object other) =>
      other is _User && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

class _KeyWithResourceKey {
  const _KeyWithResourceKey(this.id);

  final int id;

  String get resourceKey => 'key_$id';
}

class _KeyWithToString {
  const _KeyWithToString(this.id);

  final int id;

  @override
  String toString() => 'plain_$id';
}

class _RecordingLogger implements ResourceLogger {
  final records = <(LoggerLevel, String)>[];

  @override
  void trace(
    LoggerLevel level,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    records.add((level, message));
  }

  Iterable<String> messages(LoggerLevel level) =>
      records.where((r) => r.$1 == level).map((r) => r.$2);
}

FlutterSecureResourceStorage<String, String> _storage(
  String name, {
  TimestampProvider? timestampProvider,
  ResourceLogger? logger,
}) => FlutterSecureResourceStorage<String, String>(
  storageName: name,
  decode: (json) => json as String,
  timestampProvider: timestampProvider ?? const TimestampProvider(),
  logger: logger,
);

void main() {
  const plugin = FlutterSecureStorage();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('FlutterSecureResourceStorage', () {
    test('returns null if there is no value', () async {
      expect(await _storage('test').getOrNull('key'), isNull);
    });

    test('stores value with current timestamp', () async {
      final storage = _storage('test');
      final before = DateTime.now().millisecondsSinceEpoch;
      await storage.put('key', 'secret');
      final after = DateTime.now().millisecondsSinceEpoch;

      final entry = await storage.getOrNull('key');
      expect(entry?.value, 'secret');
      expect(entry?.storeTime, inInclusiveRange(before, after));
    });

    test('stores value with timestamp of provider or explicit one', () async {
      final storage = _storage(
        'test',
        timestampProvider: TimestampProvider.from(() => 123),
      );
      await storage.put('a', '1');
      await storage.put('b', '2', storeTime: 0);
      expect((await storage.getOrNull('a'))?.storeTime, 123);
      expect((await storage.getOrNull('b'))?.storeTime, 0);
    });

    test('stores value by key with namespace in format time:json', () async {
      final storage = _storage(
        'token',
        timestampProvider: TimestampProvider.from(() => 123),
      );
      await storage.put('user', 'a:b"c');
      expect(await plugin.readAll(), {'token:user': r'123:"a:b\"c"'});
    });

    test('overrides value with the same key', () async {
      final storage = _storage('test');
      await storage.put('key', '1');
      await storage.put('key', '2');
      expect((await storage.getOrNull('key'))?.value, '2');
    });

    test('removes only requested value', () async {
      final storage = _storage('test');
      await storage.put('a', '1');
      await storage.put('b', '2');
      await storage.remove('a');
      await storage.remove('missing');
      expect(await storage.getOrNull('a'), isNull);
      expect((await storage.getOrNull('b'))?.value, '2');
    });

    test('clear deletes values of this storage only', () async {
      final first = _storage('first');
      final second = _storage('second');
      await plugin.write(key: 'external', value: 'value');
      await first.put('a', '1');
      await first.put('b', '2');
      await second.put('a', '3');

      await first.clear();
      expect(await first.getOrNull('a'), isNull);
      expect(await first.getOrNull('b'), isNull);
      expect((await second.getOrNull('a'))?.value, '3');
      expect(await plugin.read(key: 'external'), 'value');
    });

    test('clear does not touch storage with similar name', () async {
      final first = _storage('token');
      final second = _storage('token2');
      await first.put('a', '1');
      await second.put('a', '2');
      await first.clear();
      expect((await second.getOrNull('a'))?.value, '2');
    });

    test('clearAllStorage deletes everything', () async {
      final storage = _storage('test');
      await plugin.write(key: 'external', value: 'value');
      await storage.put('a', '1');
      await storage.clearAllStorage();
      expect(await plugin.readAll(), isEmpty);
    });

    test('storages with the same name share data', () async {
      await _storage('shared').put('key', '1');
      expect((await _storage('shared').getOrNull('key'))?.value, '1');
      expect(await _storage('other').getOrNull('key'), isNull);
    });

    test('supports different types of values', () async {
      Future<void> check<V>(V value, StorageDecoder<V> decode) async {
        final storage = FlutterSecureResourceStorage<String, V>(
          storageName: 'types',
          decode: decode,
        );
        await storage.put('$V', value);
        expect((await storage.getOrNull('$V'))?.value, value);
      }

      await check<int>(1, (json) => json as int);
      await check<bool>(true, (json) => json as bool);
      await check<String>('text: ✓', (json) => json as String);
      await check<List<String>>([
        'a',
        'b',
      ], (json) => (json as List).cast<String>());
      await check<_User>(const _User(1, 'Jöhn'), _User.fromJson);
    });

    test('returns null and logs error if value can not be decoded', () async {
      final logger = _RecordingLogger();
      await _storage('test').put('key', 'text');
      final storage = FlutterSecureResourceStorage<String, _User>(
        storageName: 'test',
        decode: _User.fromJson,
        logger: logger,
      );
      expect(await storage.getOrNull('key'), isNull);
      expect(logger.messages(LoggerLevel.error), isNotEmpty);
    });

    test('returns null if stored entry has unknown format', () async {
      final logger = _RecordingLogger();
      FlutterSecureStorage.setMockInitialValues({
        'test:no_divider': 'value',
        'test:no_time': 'abc:"value"',
        'test:not_json': '123:value',
      });
      final storage = _storage('test', logger: logger);
      expect(await storage.getOrNull('no_divider'), isNull);
      expect(await storage.getOrNull('no_time'), isNull);
      expect(await storage.getOrNull('not_json'), isNull);
      expect(
        logger.messages(LoggerLevel.error).length,
        greaterThanOrEqualTo(3),
      );
    });

    test('uses executor for encoding and decoding', () async {
      var tasks = 0;
      FutureOr<T> executor<T>(FutureOr<T> Function() task) {
        tasks++;
        return task();
      }

      final storage = FlutterSecureResourceStorage<String, String>(
        storageName: 'test',
        decode: (json) => json as String,
        executor: executor,
      );
      await storage.put('key', 'value');
      expect(tasks, 1);
      await storage.getOrNull('key');
      expect(tasks, 2);
    });

    test('toString contains storage name', () {
      expect(_storage('my_storage').toString(), contains('my_storage'));
    });
  });

  group('keys', () {
    test('object with resourceKey field is used as key', () async {
      final logger = _RecordingLogger();
      final storage = FlutterSecureResourceStorage<_KeyWithResourceKey, int>(
        storageName: 'test',
        decode: (json) => json as int,
        logger: logger,
      );
      await storage.put(const _KeyWithResourceKey(1), 1);
      expect((await storage.getOrNull(const _KeyWithResourceKey(1)))?.value, 1);
      expect(await storage.getOrNull(const _KeyWithResourceKey(2)), isNull);
      expect((await plugin.readAll()).keys, ['test:key_1']);
      expect(logger.messages(LoggerLevel.warning), isEmpty);
    });

    test('toString of other objects is used as key with warning', () async {
      final logger = _RecordingLogger();
      final storage = FlutterSecureResourceStorage<_KeyWithToString, int>(
        storageName: 'test',
        decode: (json) => json as int,
        logger: logger,
      );
      await storage.put(const _KeyWithToString(1), 1);
      expect((await storage.getOrNull(const _KeyWithToString(1)))?.value, 1);
      expect((await plugin.readAll()).keys, ['test:plain_1']);
      expect(logger.messages(LoggerLevel.warning), isNotEmpty);
    });

    test('any string can be used as key', () async {
      final storage = _storage('test');
      final keys = ['', 'a:b', 'ключ ✓', 'https://example.com/${'p/' * 300}'];
      for (final key in keys) {
        await storage.put(key, 'value of $key');
      }
      for (final key in keys) {
        expect((await storage.getOrNull(key))?.value, 'value of $key');
      }
    });
  });

  group('FlutterSecureResourceStorageProvider', () {
    const provider = FlutterSecureResourceStorageProvider();

    test('creates storage with requested name', () async {
      final storage = provider.createStorage<String, String>(
        storageName: 'provided',
        decode: (json) => json as String,
        timestampProvider: TimestampProvider.from(() => 5),
      );
      expect(storage, isA<FlutterSecureResourceStorage<String, String>>());
      await storage.put('key', 'value');
      expect(await plugin.readAll(), {'provided:key': '5:"value"'});
    });

    test('requires decoder', () {
      expect(
        () => provider.createStorage<String, String>(storageName: 'test'),
        throwsArgumentError,
      );
    });
  });

  test('custom plugin instance can be provided', () async {
    final storage = FlutterSecureResourceStorage<String, String>(
      storageName: 'test',
      decode: (json) => json as String,
      storage: const FlutterSecureStorage(
        aOptions: AndroidOptions(storageNamespace: 'custom'),
      ),
    );
    await storage.put('key', 'value');
    expect((await storage.getOrNull('key'))?.value, 'value');
  });
}
