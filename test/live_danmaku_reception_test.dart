import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/live/live_dm_info/data.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_status.dart';
import 'package:PiliPlus/tcp/live.dart';
import 'package:PiliPlus/models_new/live/live_danmaku/danmaku_msg.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:PiliPlus/pages/live_room/controller.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/services/windows_video_tab_service.dart';
import 'package:PiliPlus/utils/global_data.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';

class _Player extends Fake implements PlPlayerController {
  @override
  bool get showDanmaku => true;
  @override
  bool visible = true;
  @override
  PlayerStatus get playerStatus => PlayerStatus.playing;
  @override
  final enableShowLiveDanmaku = true.obs;
}

class _Canvas extends Fake implements DanmakuController<DanmakuExtra> {
  final items = <DanmakuContentItem<DanmakuExtra>>[];
  @override
  bool Function(DanmakuContentItem<DanmakuExtra>) get addDanmaku => (item) {
    items.add(item);
    return true;
  };
}

DanmakuMsg _history(String text) => DanmakuMsg.fromPrefetch({
  'id_str': text,
  'text': text,
  'emots': {
    '[x]': {'url': 'x'},
  },
  'user': {
    'uid': '123',
    'base': {'name': 'viewer'},
  },
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final dir = await Directory('.dart_tool').createTemp('live-reception-');
    Hive.init(dir.path);
    GStorage.setting = await Hive.openBox('setting', bytes: Uint8List(0));
    GStorage.video = await Hive.openBox('video', bytes: Uint8List(0));
    GStorage.localCache = await Hive.openBox('localCache', bytes: Uint8List(0));
    GlobalData().showMedal = true;
    WindowsVideoTabService.enabledOverride = true;
    addTearDown(() async {
      WindowsVideoTabService.enabledOverride = null;
      await Hive.close();
      await dir.delete(recursive: true);
    });
  });

  Uint8List raw(List<int> bytes, {int ver = 0}) => Uint8List.fromList([
    ...PackageHeader(
      protocolVer: ver,
      operationCode: 5,
      seq: 1,
    ).toBytes(bytes.length),
    ...bytes,
  ]);
  Uint8List dm(
    String text, {
    String cmd = 'DANMU_MSG',
    bool check = true,
    bool emotes = true,
    bool stringUid = false,
  }) {
    final first = List<dynamic>.filled(16, 0);
    first[15] = {
      'user': {
        'uid': stringUid ? '123' : 123,
        'base': {'name': 'viewer'},
      },
      'extra': jsonEncode({
        'id_str': text,
        'color': 16777215,
        'mode': 1,
        'dm_type': 0,
        if (!emotes)
          'emots': {
            '[x]': {'url': 'x'},
          },
      }),
    };
    final info = List<dynamic>.filled(10, 0);
    info[0] = first;
    info[1] = text;
    info[2] = [123, 'viewer'];
    info[9] = check ? {'ts': 123, 'ct': 'ok'} : null;
    return raw(utf8.encode(jsonEncode({'cmd': cmd, 'info': info})));
  }

  final config = LiveDmInfoData.fromJson({
    'token': 'test',
    'host_list': [
      {'host': '127.0.0.1', 'wss_port': 12345},
    ],
  });
  _Room room(_Canvas screen) => _Room()
    ..isMainLogin = false
    ..roomId = 1
    ..plPlayerController = _Player()
    ..danmakuController = screen
    ..autoScroll = false
    ..dmInfo = config;
  test('mixed message formats reach both chat and canvas', () {
    HttpOverrides.runZoned(() {
      final screen = _Canvas();
      final r = room(screen)..startLiveMsgStream();
      final channel = r.msgStream!;
      int packets = 0;
      channel
        ..addEventListener((_) {
          packets++;
        })
        ..onData(
          raw(
            zlib.encode([
              ...dm('first'),
              ...dm('suffix', cmd: 'DANMU_MSG:4:0:2:2:2:0'),
              ...dm('no-check', check: false),
              ...dm('bad-emote', emotes: false),
              ...dm('str-uid', stringUid: true),
              ...dm('last'),
            ]),
            ver: 2,
          ),
        );

      expect(packets, 6);
      expect(r.messages.map((m) => m.text), [
        'first',
        'suffix',
        'no-check',
        'bad-emote',
        'str-uid',
        'last',
      ]);
      expect(screen.items.map((i) => i.text), [
        'first',
        'suffix',
        'no-check',
        'bad-emote',
        'str-uid',
        'last',
      ]);
      r.stopLiveMsgStream();
    }, createHttpClient: (_) => _Hold());
  });
  final auth = Uint8List.fromList([
    ...const PackageHeader(
      protocolVer: 1,
      operationCode: 8,
      seq: 1,
    ).toBytes(10),
    ...utf8.encode('{"code":0}'),
  ]);
  test('reconnect merges history without replaying it or accepting stale responses', () async {
    await HttpOverrides.runZoned(() async {
      final screen = _Canvas();
      final r = room(screen)..startLiveMsgStream();
      addTearDown(r.stopLiveMsgStream);
      r.msgStream!
        ..onData(auth)
        ..onData(dm('before'));
      final stale = r.pending;
      r
        ..stopLiveMsgStream()
        ..dmInfo = config
        ..startLiveMsgStream();
      r.msgStream!
        ..onData(auth)
        ..onData(dm('after'));
      expect(r.prefetches, 2);
      r.updateBlockRules(['blocked'], []);
      stale.complete(Success([_history('stale')]));
      r.pending.complete(
        Success([
          for (final s in ['before', 'missing', 'missing', 'blocked', 'after'])
            _history(s),
        ]),
      );
      await Future<void>.delayed(Duration.zero);
      expect(r.messages.map((m) => m.text), ['before', 'missing', 'after']);
      expect(screen.items.map((m) => m.text), ['before', 'after']);
    }, createHttpClient: (_) => _Hold());
  });
  test(
    'history before live delivery keeps one chat row and one canvas item',
    () async {
      await HttpOverrides.runZoned(() async {
        final screen = _Canvas();
        final r = room(screen)..startLiveMsgStream();
        addTearDown(r.stopLiveMsgStream);
        r.msgStream!.onData(auth);
        r.pending.complete(Success([_history('same')]));
        await Future<void>.delayed(Duration.zero);
        r.msgStream!.onData(dm('same'));
        r.updateBlockRules([], [123]);
        r.msgStream!.onData(dm('blocked', stringUid: true));
        expect(r.messages.map((m) => m.text), ['same']);
        expect(screen.items.map((m) => m.text), ['same']);
      }, createHttpClient: (_) => _Hold());
    },
  );
  test('rejected authentication closes once without fetching history', () {
    var closed = 0;
    final body = utf8.encode('{"code":-101}');
    final frame = Uint8List.fromList([
      ...const PackageHeader(
        protocolVer: 1,
        operationCode: 8,
        seq: 1,
      ).toBytes(body.length),
      ...body,
    ]);
    LiveMessageStream(
        streamToken: '',
        roomId: 1,
        uid: 0,
        servers: const [],
        onAuthenticated: () => fail('unexpected authentication'),
        onClosed: () => closed++,
      )
      ..onData(frame)
      ..onData(auth)
      ..close();
    expect(closed, 1);
  });
  test('valid compressed burst', () {
    HttpOverrides.runZoned(() {
      final screen = _Canvas();
      final r = room(screen)..startLiveMsgStream();
      r.msgStream!.onData(
        raw(
          zlib.encode([for (int i = 0; i < 200; i++) ...dm('msg$i')]),
          ver: 2,
        ),
      );

      expect(r.messages.length, 200);
      expect(screen.items.length, 200);
      r.stopLiveMsgStream();
    }, createHttpClient: (_) => _Hold());
  });
  test('malformed JSON in compressed batch', () {
    final messages = <dynamic>[];
    var closed = 0;
    final channel =
        LiveMessageStream(
            streamToken: '',
            roomId: 1,
            uid: 0,
            servers: [],
            onClosed: () => closed++,
          )
          ..addEventListener(messages.add)
          ..onData(
            raw(
              zlib.encode([
                ...dm('first'),
                ...raw([123]),
                ...dm('last'),
              ]),
              ver: 2,
            ),
          );

    expect(messages.map((m) => m['info'][1]), ['first', 'last']);
    expect(closed, 0);
    channel.close(notify: false);
  });
}

class _Room extends LiveRoomController {
  _Room() : super('test');
  int prefetches = 0;
  late Completer<LoadingState<List<DanmakuMsg>?>> pending;
  @override
  Future<LoadingState<List<DanmakuMsg>?>> fetchRecentDM() {
    prefetches++;
    pending = Completer();
    return pending.future;
  }

  @override
  Future<void> getSuperChatMsg() async {}
}

class _Hold extends Fake implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) =>
      Completer<HttpClientRequest>().future;
  @override
  Future<HttpClientRequest> getUrl(Uri url) =>
      Completer<HttpClientRequest>().future;
}
