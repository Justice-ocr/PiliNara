import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:get/get.dart';

/// One instance per live room controller, independent of the focused tab.
class WindowsLiveAnchor {
  final _play = Rxn<({int roomId, int? shortId, int? uid})>();
  final _info = Rxn<({int roomId, int? uid})>();

  void updatePlay({required int roomId, int? shortId, required int? uid}) {
    if (roomId <= 0) return;
    _play.value = (roomId: roomId, shortId: shortId, uid: uid);
  }

  void updateInfo({required int requestedRoomId, required int? uid}) {
    if (requestedRoomId <= 0) return;
    final play = _play.value;
    if (play != null &&
        requestedRoomId != play.roomId &&
        requestedRoomId != play.shortId) {
      return;
    }
    _info.value = (roomId: requestedRoomId, uid: uid);
  }

  // The two requests run concurrently. The play response can resolve a
  // short room number to its canonical ID before the H5 response arrives.
  int? uidFor(int roomId) {
    if (roomId <= 0) return null;
    final play = _play.value;
    final info = _info.value;
    if (play != null) {
      if (roomId != play.roomId && roomId != play.shortId) return null;
      if (play.uid case final uid? when uid > 0) return uid;
      if (info?.roomId != play.roomId && info?.roomId != play.shortId) {
        return null;
      }
    } else if (info?.roomId != roomId) {
      return null;
    }
    final uid = info?.uid;
    return uid != null && uid > 0 ? uid : null;
  }

  static bool matches(int? anchorUid, int? senderUid) =>
      senderUid != null && senderUid > 0 && senderUid == anchorUid;

  DanmakuContentItem<DanmakuExtra> forScreen(
    int roomId,
    DanmakuContentItem<DanmakuExtra> item,
  ) {
    final extra = item.extra;
    if (extra is! LiveDanmaku || !matches(uidFor(roomId), extra.mid)) {
      return item;
    }
    return _AnchorDanmaku(item);
  }
}

// The canvas renders content.text. Keep the payload for copy and report,
// including a literal prefix typed by a viewer or the anchor.
class _AnchorDanmaku extends DanmakuContentItem<DanmakuExtra> {
  _AnchorDanmaku(DanmakuContentItem<DanmakuExtra> source)
    : original = source.text,
      super(
        '【主播】${source.text}',
        color: source.color,
        type: source.type,
        selfSend: source.selfSend,
        isColorful: source.isColorful,
        count: source.count,
        countPosition: source.countPosition,
        fontSize: source.fontSize,
        extra: source.extra,
      );

  final String original;
}

extension LiveDanmakuActions on DanmakuContentItem<DanmakuExtra> {
  String get actionText => switch (this) {
    _AnchorDanmaku(:final original) => original,
    _ => text,
  };
}
