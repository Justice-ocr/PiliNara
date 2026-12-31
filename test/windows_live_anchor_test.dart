import 'dart:io';
import 'dart:typed_data';

import 'package:PiliPlus/models_new/live/live_danmaku/danmaku_msg.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:PiliPlus/pages/live_room/controller.dart';
import 'package:PiliPlus/pages/live_room/widgets/chat_panel.dart';
import 'package:PiliPlus/pages/member/widget/medal_widget.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/services/windows_video_tab_service.dart';
import 'package:PiliPlus/utils/global_data.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/windows_ui/features/live/windows_live_anchor.dart';
import 'package:PiliPlus/windows_ui/foundation/windows_neo_theme.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

class _Player extends Fake implements PlPlayerController {
  @override
  bool get showDanmaku => true;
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

DanmakuMsg _prefetch(int uid, {bool medal = false, int? reply}) =>
    DanmakuMsg.fromPrefetch({
      'id_str': 'dm-$uid',
      'text': '消息$uid',
      'dm_type': 0,
      'check_info': {'ts': 1, 'ct': 'check'},
      'user': {
        'uid': uid,
        'base': {'name': '同名'},
        if (medal)
          'medal': {
            'is_light': 1,
            'name': '粉丝',
            'level': 5,
            'ruid': 42,
            'v2_medal_color_start': '#336699ff',
            'v2_medal_color_text': '#ffffff',
          },
      },
      if (reply != null) 'reply': {'reply_mid': reply, 'reply_uname': '同名'},
    });

void main() {
  setUpAll(() async {
    final dir = await Directory('.dart_tool').createTemp('live-anchor-');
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

  test('only matching positive sender and room owner UIDs qualify', () {
    for (final invalid in [null, 0, -1]) {
      expect(WindowsLiveAnchor.matches(invalid, invalid), isFalse);
      expect(WindowsLiveAnchor.matches(invalid, 42), isFalse);
      expect(WindowsLiveAnchor.matches(42, invalid), isFalse);
    }
    expect(WindowsLiveAnchor.matches(42, 142), isFalse);
    expect(WindowsLiveAnchor.matches(42, 42), isTrue);
  });

  test('play UID wins over late H5, with short room ID fallback', () {
    final anchor = WindowsLiveAnchor()
      ..updatePlay(roomId: 1234, shortId: 12, uid: null)
      ..updateInfo(requestedRoomId: 12, uid: 42);
    expect(anchor.uidFor(1234), 42);
    expect(anchor.uidFor(0), isNull);
    anchor
      ..updatePlay(roomId: 1234, shortId: 12, uid: 77)
      ..updateInfo(requestedRoomId: 12, uid: 42);
    expect(anchor.uidFor(1234), 77);
    expect(anchor.uidFor(12), 77);
    expect(anchor.uidFor(2222), isNull);
  });

  test('live canvas preserves original text, metadata and self-send', () {
    final canvas = _Canvas();
    final room = LiveRoomController('room-1')
      ..roomId = 1
      ..plPlayerController = _Player()
      ..danmakuController = canvas
      ..autoScroll = false;
    room.windowsAnchor?.updatePlay(roomId: 1, uid: 42);
    for (final uid in [42, 43, 0, -1]) {
      const raw = '【主播】原文[笑]';
      final extra = LiveDanmaku(id: 'x', mid: uid, dmType: 0, ts: 1, ct: 2);
      final msg = DanmakuMsg(name: '同名', text: raw, extra: extra);
      final source = DanmakuContentItem<DanmakuExtra>(
        raw,
        color: Colors.amber,
        type: .top,
        selfSend: uid != 42,
        extra: extra,
      );
      room.addDm(msg, source);
      final shown = canvas.items.last;
      final marked = Platform.isWindows && uid == 42;
      expect(shown.text, marked ? '【主播】$raw' : raw);
      if (!marked) expect(shown, same(source));
      expect(shown.actionText, raw);
      expect(shown.extra, same(extra));
      expect(shown.selfSend, source.selfSend);
      expect(shown.color, source.color);
      expect(shown.type, source.type);
      expect(room.messages.last, same(msg));
      expect(msg.toJson()['text'], raw);
    }
  });

  test('split rooms and late replies do not share anchor identity', () {
    final a = WindowsLiveAnchor()..updatePlay(roomId: 1, uid: 42);
    final b = WindowsLiveAnchor()..updateInfo(requestedRoomId: 2, uid: 43);
    final item = DanmakuContentItem<DanmakuExtra>(
      '你好',
      extra: _prefetch(42).extra,
    );
    expect(a.forScreen(1, item).text, '【主播】你好');
    expect(b.forScreen(2, item), same(item));
    a.updateInfo(requestedRoomId: 1, uid: 42);
    expect(a.forScreen(2, item), same(item));
    expect(a.forScreen(1, item).actionText, '你好');
    a
      ..updatePlay(roomId: 2, uid: 0)
      ..updateInfo(requestedRoomId: 2, uid: 43)
      ..updateInfo(requestedRoomId: 1, uid: 42);
    expect(a.uidFor(2), 43);
    expect(a.forScreen(2, item), same(item));
    expect(a.uidFor(1), isNull);
  });

  test('unknown owner never marks a frame or mutates a previous one', () {
    final anchor = WindowsLiveAnchor();
    final item = DanmakuContentItem<DanmakuExtra>(
      '新消息',
      extra: _prefetch(42).extra,
    );
    final initial = anchor.forScreen(1, item);
    anchor.updateInfo(requestedRoomId: 1, uid: -1);
    expect(anchor.forScreen(1, item), same(item));
    anchor.updatePlay(roomId: 1, uid: 42);
    expect(anchor.forScreen(1, item).text, '【主播】新消息');
    expect(initial.text, '新消息');
  });

  for (final brightness in Brightness.values) {
    testWidgets('preload, late identity, reply and medal in $brightness', (
      tester,
    ) async {
      final room = LiveRoomController('chat')
        ..roomId = 1
        ..scrollController = ScrollController();
      addTearDown(room.scrollController.dispose);
      final owner = _prefetch(42);
      final viewer = _prefetch(43, medal: true, reply: 42);
      room.messages.addAll([owner, viewer]);
      await tester.pumpWidget(
        MaterialApp(
          theme: WindowsNeoTheme.apply(ThemeData(brightness: brightness)),
          home: Scaffold(
            body: LiveRoomChatPanel(
              liveRoomController: room,
              isPP: false,
              hideSuperChat: true,
              onAtUser: (_) {},
            ),
          ),
        ),
      );
      final badge = find.text('主播');
      expect(badge, findsNothing);
      expect(find.byType(MedalWidget), findsOneWidget);
      room.windowsAnchor?.updateInfo(requestedRoomId: 1, uid: 42);
      await tester.pumpAndSettle();
      if (!Platform.isWindows) {
        expect(badge, findsNothing);
        return;
      }
      expect(badge, findsOneWidget);
      expect(
        tester.getCenter(badge).dy,
        lessThan(tester.getCenter(find.byType(MedalWidget)).dy),
      );
      expect(viewer.reply?.mid, 42);
      expect(owner.medalInfo, isNull);
      expect(owner.text, '消息42');
      final style = tester.widget<Text>(badge).style!;
      final scheme = ColorScheme.of(tester.element(badge));
      expect(style.color, scheme.onPrimaryContainer);
      final background = scheme.primaryContainer.computeLuminance();
      final foreground = style.color!.computeLuminance();
      final ratio = (foreground + .05) / (background + .05);
      expect(ratio > 1 ? ratio : 1 / ratio, greaterThanOrEqualTo(4.5));
      room.windowsAnchor!.updatePlay(roomId: 1, uid: 43);
      await tester.pumpAndSettle();
      expect(badge, findsOneWidget);
      expect(
        tester.getCenter(badge).dx,
        greaterThan(tester.getCenter(find.byType(MedalWidget)).dx),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
