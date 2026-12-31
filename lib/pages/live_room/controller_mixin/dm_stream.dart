part of 'package:PiliPlus/pages/live_room/controller.dart';

mixin _LiveDMStreamMixin
    on
        GetxController,
        _LiveDMTrimMixin,
        _LiveSCMixin,
        _LiveDMMixin,
        _LiveBlockMixin {
  final windowsAnchor = Platform.isWindows ? WindowsLiveAnchor() : null;

  LiveMessageStream? _msgStream;
  LiveMessageStream? get msgStream => _msgStream;

  late final headerKey = GlobalKey<TimeBatteryMixin>();
  late final RxString title = ''.obs;
  late final RxnString onlineCount = RxnString();
  late final RxnString watchedShow = RxnString();
  Widget get watchedWidget => Obx(() {
    if (isUnstartedRoom.value) {
      return const SizedBox.shrink();
    }
    if (watchedShow.value case final watchedShow?) {
      return Text(
        watchedShow,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.white,
        ),
      );
    }
    return const SizedBox.shrink();
  });

  Timer? _liveMsgReconnectTimer;
  bool _liveMsgStartInFlight = false;
  int _liveMsgRequestId = 0;

  void startLiveMsgStream() {
    if (_msgStream != null ||
        _liveMsgStartInFlight ||
        isControllerClosed ||
        (WindowsVideoTabService.enabled &&
            !plPlayerController.visible &&
            !isInPipMode.value)) {
      return;
    }
    if (messages.isEmpty) {
      prefetchDM();
      if (showSuperChat) {
        getSuperChatMsg();
      }
    }
    if (dmInfo != null) {
      initDm(dmInfo!);
      return;
    }
    _liveMsgStartInFlight = true;
    final requestId = ++_liveMsgRequestId;
    unawaited(_fetchLiveMsgToken(requestId));
  }

  Future<void> _fetchLiveMsgToken(int requestId) async {
    try {
      final res = await LiveHttp.liveRoomGetDanmakuToken(roomId: roomId);
      if (requestId != _liveMsgRequestId || isControllerClosed) return;
      if (res case Success(:final response)) {
        if (response.hostList.isEmpty) {
          _scheduleLiveMsgReconnect();
        } else {
          initDm(dmInfo = response);
        }
      } else {
        _scheduleLiveMsgReconnect();
      }
    } catch (error, stackTrace) {
      if (kDebugMode) Utils.reportError(error, stackTrace);
      if (requestId == _liveMsgRequestId) {
        _scheduleLiveMsgReconnect();
      }
    } finally {
      if (requestId == _liveMsgRequestId) {
        _liveMsgStartInFlight = false;
      }
    }
  }

  void _scheduleLiveMsgReconnect() {
    if (isControllerClosed ||
        (!plPlayerController.visible && !isInPipMode.value) ||
        (!isUnstartedRoom.value &&
            !plPlayerController.playerStatus.isPlaying)) {
      return;
    }
    _liveMsgReconnectTimer?.cancel();
    _liveMsgReconnectTimer = Timer(const Duration(seconds: 2), () {
      _liveMsgReconnectTimer = null;
      startLiveMsgStream();
    });
  }

  void initDm(LiveDmInfoData info) {
    if (info.hostList.isEmpty || isControllerClosed) return;
    late final LiveMessageStream stream;
    stream = LiveMessageStream(
      streamToken: info.token,
      roomId: roomId,
      uid: Accounts.heartbeat.mid,
      servers: info.hostList
          .map((host) => 'wss://${host.host}:${host.wssPort}/sub')
          .toList(),
      onClosed: () {
        if (!identical(_msgStream, stream)) return;
        _msgStream = null;
        dmInfo = null;
        _scheduleLiveMsgReconnect();
      },
    );
    _msgStream = stream
      ..addEventListener(_danmakuListener)
      ..init();
  }

  void addDm(dynamic msg, [DanmakuContentItem<DanmakuExtra>? item]) {
    _trimDm();

    if (plPlayerController.showDanmaku) {
      if (item != null && plPlayerController.enableShowLiveDanmaku.value) {
        danmakuController?.addDanmaku(
          windowsAnchor?.forScreen(roomId, item) ?? item,
        );
      }
      if (autoScroll && !disableAutoScroll.value) {
        messages.add(msg);
        scrollToBottom();
        return;
      }
    }

    messages.addOnly(msg);
  }

  @pragma('vm:notify-debugger-on-exception')
  void _danmakuListener(dynamic obj) {
    try {
      // logger.i(' 原始弹幕消息 ======> ${jsonEncode(obj)}');
      switch (obj['cmd']) {
        case 'DANMU_MSG':
          final info = obj['info'];
          final first = info[0];
          final content = first[15];
          final user = content['user'];
          // final midHash = first[7];
          final uid = user['uid'] as int;
          final msg = info[1];
          if (isBlocked(msg, uid)) {
            return;
          }
          final Map<String, dynamic> extra = jsonDecode(content['extra']);
          final name = user['base']['name'];
          BaseEmote? uemote;
          if (first[13] case Map<String, dynamic> map) {
            uemote = BaseEmote.fromJson(map);
          }
          final checkInfo = info[9];
          final liveExtra = LiveDanmaku(
            id: extra['id_str'],
            mid: uid,
            dmType: extra['dm_type'],
            ts: checkInfo['ts'],
            ct: checkInfo['ct'],
          );
          Owner? reply;
          final replyMid = extra['reply_mid'];
          if (replyMid != null && replyMid != 0) {
            reply = Owner(
              mid: replyMid,
              name: extra['reply_uname'],
            );
          }
          addDm(
            DanmakuMsg(
              name: name,
              text: msg,
              emots: (extra['emots'] as Map<String, dynamic>?)?.map(
                (k, v) => MapEntry(k, BaseEmote.fromJson(v)),
              ),
              uemote: uemote,
              extra: liveExtra,
              reply: reply,
              medalInfo: GlobalData().showMedal
                  ? UinfoMedal.lightMedal(user['medal'])
                  : null,
            ),
            DanmakuContentItem(
              msg,
              color: DanmakuOptions.blockColorful
                  ? Colors.white
                  : DmUtils.decimalToColor(extra['color']),
              type: DmUtils.getPosition(extra['mode']),
              // extra['send_from_me'] is invalid
              selfSend: isMainLogin && uid == mid,
              extra: liveExtra,
            ),
          );
          break;
        case 'SUPER_CHAT_MESSAGE' when showSuperChat:
          final item = SuperChatItem.fromJson(obj['data'], roomId);
          superChatMsg.insert(0, item);
          addDm(item);
          if (!enableFSSC) return;
          if (Platform.isAndroid && AndroidHelper.isPipMode) return;
          if (plPlayerController.showDanmaku &&
              (isFullScreen || plPlayerController.isDesktopPip)) {
            fsSC.value = item.copyWith(
              endTime: math.min(
                item.endTime,
                DateTime.now().millisecondsSinceEpoch ~/ 1000 + 10,
              ),
            );
          }
          break;
        // case 'SUPER_CHAT_MESSAGE_DELETE' when showSuperChat:
        //   if (obj['roomid'] == roomId) {
        //     final ids = obj['data']?['ids'] as List?;
        //     if (ids != null && ids.isNotEmpty) {
        //       if (superChatType == .valid) {
        //         superChatMsg.removeWhere((e) => ids.contains(e.id));
        //       } else {
        //         bool? refresh;
        //         for (final id in ids) {
        //           if (superChatMsg.firstWhereOrNull((e) => e.id == id)
        //               case final item?) {
        //             item.deleted = true;
        //             refresh ??= true;
        //           }
        //         }
        //         if (refresh ?? false) {
        //           superChatMsg.refresh();
        //         }
        //       }
        //     }
        //   }
        case 'WATCHED_CHANGE':
          watchedShow.value = obj['data']['text_large'];
          break;
        case 'ONLINE_RANK_COUNT':
          onlineCount.value = NumUtils.numFormat(obj['data']['count']);
          break;
        case 'ROOM_CHANGE':
          title.value = obj['data']['title'];
          break;
        case 'MESSAGEBOX_USER_MEDAL_CHANGE':
          if (kDebugMode) {
            debugPrint(Utils.jsonEncoder.convert(obj));
          }
          if (isMainLogin) {
            final json = obj['data']['uinfo_medal'];
            final updateRuid = json['ruid'];
            final medalRuid = medal.rawValue?.ruid;
            if (medalRuid == updateRuid ||
                (medalRuid == null && updateRuid == ruid)) {
              medal.value = .fromJson(json);
            }
          }
          break;
      }
    } catch (e, s) {
      if (kDebugMode) {
        Utils.reportError(e, s);
      }
    }
  }

  void stopLiveMsgStream() {
    _liveMsgRequestId++;
    _liveMsgReconnectTimer?.cancel();
    _liveMsgReconnectTimer = null;
    _liveMsgStartInFlight = false;
    final stream = _msgStream;
    _msgStream = null;
    stream?.close(notify: false);
    dmInfo = null;
  }
}
