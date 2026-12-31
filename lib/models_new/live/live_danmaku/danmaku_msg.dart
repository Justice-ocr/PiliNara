import 'dart:convert';

import 'package:PiliPlus/models/model_owner.dart';
import 'package:PiliPlus/models_new/live/live_danmaku/live_emote.dart';
import 'package:PiliPlus/models_new/live/live_medal_wall/uinfo_medal.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:PiliPlus/utils/global_data.dart';

class DanmakuMsg {
  final String name;
  final String text;
  final Map<String, BaseEmote>? emots;
  final BaseEmote? uemote;
  final Owner? reply;
  final LiveDanmaku extra;
  final UinfoMedal? medalInfo;

  const DanmakuMsg({
    required this.name,
    required this.text,
    this.emots,
    this.uemote,
    this.reply,
    required this.extra,
    this.medalInfo,
  });

  static int? _int(dynamic value) => switch (value) {
    int n => n,
    String s => int.tryParse(s, radix: 10),
    _ => null,
  };

  static BaseEmote? _emote(dynamic value) {
    if (value is! Map<String, dynamic>) return null;
    if (value
        case {
          'url': String url,
          'emoticon_unique': String key,
          'width': num width,
        }
        when url.isNotEmpty && key.isNotEmpty && width > 0) {
      final height = value['height'];
      if (height == null || (height is num && height > 0)) {
        return BaseEmote.fromJson(value);
      }
    }
    return null;
  }

  static UinfoMedal? _medal(dynamic value) {
    if (!GlobalData().showMedal || value is! Map<String, dynamic>) return null;
    try {
      return UinfoMedal.lightMedal(value);
    } on TypeError {
      return null;
    }
  }

  static ({DanmakuMsg message, int color, int mode})? fromLive(dynamic info) {
    if (info is! List ||
        info.length < 2 ||
        info[0] is! List ||
        info[1] is! String) {
      return null;
    }
    final first = info[0] as List;
    final content = first.elementAtOrNull(15);
    final user = content is Map ? content['user'] : null;
    final sender = info.elementAtOrNull(2);
    final legacy = sender is List ? sender : const [];
    final uid =
        _int(user is Map ? user['uid'] : null) ?? _int(legacy.firstOrNull);
    final base = user is Map ? user['base'] : null;
    final name =
        (base is Map ? base['name'] : null) ?? legacy.elementAtOrNull(1);
    if (uid == null || name is! String) return null;

    dynamic extra = content is Map ? content['extra'] : null;
    if (extra is String) {
      try {
        extra = jsonDecode(extra);
      } on FormatException {
        extra = null;
      }
    }
    final fields = extra is Map ? extra : const {};
    return (
      message: _parse(
        uid: uid,
        name: name,
        text: info[1],
        fields: fields,
        check: info.elementAtOrNull(9),
        reply: fields,
        emoticon: first.elementAtOrNull(13),
        medal: user is Map ? user['medal'] : null,
      ),
      color:
          _int(fields['color']) ?? _int(first.elementAtOrNull(3)) ?? 0xffffff,
      mode: _int(fields['mode']) ?? _int(first.elementAtOrNull(1)) ?? 1,
    );
  }

  factory DanmakuMsg.fromPrefetch(Map<String, dynamic> obj) {
    final user = obj['user'];
    return _parse(
      uid: _int(user['uid']) ?? (throw const FormatException('Invalid sender')),
      name: user['base']['name'],
      text: obj['text'],
      fields: obj,
      check: obj['check_info'],
      reply: obj['reply'],
      emoticon: obj['emoticon'],
      medal: user['medal'],
    );
  }

  static DanmakuMsg _parse({
    required int uid,
    required String name,
    required String text,
    required Map fields,
    required dynamic check,
    required dynamic reply,
    required dynamic emoticon,
    required dynamic medal,
  }) {
    final emots = <String, BaseEmote>{};
    if (fields['emots'] case final Map entries) {
      for (final entry in entries.entries) {
        if (entry.key is! String) continue;
        if (_emote(entry.value) case final emote?) {
          emots[entry.key] = emote;
        }
      }
    }
    final replyMid = reply is Map ? _int(reply['reply_mid']) : null;
    final checkInfo = check is Map ? check : const {};
    final id = fields['id_str'] ?? fields['id'];
    return DanmakuMsg(
      name: name,
      text: text,
      emots: emots.isEmpty ? null : emots,
      uemote: _emote(emoticon),
      reply: replyMid != null && replyMid > 0 && reply['reply_uname'] is String
          ? Owner(mid: replyMid, name: reply['reply_uname'])
          : null,
      extra: LiveDanmaku(
        id: id is String || id is int ? id : '',
        mid: uid,
        dmType: _int(fields['dm_type']) ?? 0,
        ts: checkInfo['ts'] ?? 0,
        ct: checkInfo['ct'] ?? '',
      ),
      medalInfo: _medal(medal),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'text': text,
    'emots': ?emots,
    'uemote': ?uemote?.toJson(),
    'reply': ?reply?.toJson(),
    'extra': extra.toJson(),
    'medal': ?medalInfo?.toJson(),
  };
}
