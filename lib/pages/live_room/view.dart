import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:PiliPlus/http/live.dart';
import 'package:PiliPlus/models_new/live/live_danmaku/danmaku_msg.dart';
import 'package:PiliPlus/models_new/live/live_emote/emoticon.dart';
import 'package:PiliPlus/pages/live_emote/view.dart';
import 'package:PiliPlus/pages/member/widget/medal_widget.dart';
import 'package:PiliPlus/services/windows_video_tab_service.dart';
import 'package:PiliPlus/windows_ui/features/live/windows_neo_live_mention.dart';
import 'package:PiliPlus/windows_ui/features/video/windows_neo_video_layout.dart';
import 'package:PiliPlus/windows_ui/foundation/windows_neo_theme.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_stage.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_rhythm_rail.dart';

import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/button/icon_button.dart';
import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/common/widgets/extra_hittest_stack.dart';
import 'package:PiliPlus/common/widgets/flutter/popup_menu.dart';
import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart';
import 'package:PiliPlus/common/widgets/gesture/horizontal_drag_gesture_recognizer.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/keep_alive_wrapper.dart';
import 'package:PiliPlus/common/widgets/route_aware_mixin.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart'
    show tabBarScrollPhysics;
import 'package:PiliPlus/models/common/live/live_contribution_rank_type.dart';
import 'package:PiliPlus/models_new/live/live_room_info_h5/data.dart';
import 'package:PiliPlus/models_new/live/live_superchat/item.dart';
import 'package:PiliPlus/pages/danmaku/danmaku_model.dart';
import 'package:PiliPlus/pages/fans_medal/controller.dart';
import 'package:PiliPlus/pages/fans_medal/medal_setting_mixin.dart';
import 'package:PiliPlus/pages/live_emote/controller.dart';
import 'package:PiliPlus/pages/live_room/contribution_rank/controller.dart';
import 'package:PiliPlus/pages/live_room/contribution_rank/view.dart';
import 'package:PiliPlus/pages/live_room/controller.dart';
import 'package:PiliPlus/pages/live_room/medal/medal_mixin.dart';
import 'package:PiliPlus/pages/live_room/superchat/superchat_card.dart';
import 'package:PiliPlus/pages/live_room/superchat/superchat_panel.dart';
import 'package:PiliPlus/pages/live_room/widgets/bottom_control.dart';
import 'package:PiliPlus/pages/live_room/widgets/chat_panel.dart';
import 'package:PiliPlus/pages/live_room/widgets/header_control.dart';
import 'package:PiliPlus/pages/video/widgets/player_focus.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/data_status.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_status.dart';
import 'package:PiliPlus/plugin/pl_player/utils/danmaku_options.dart';
import 'package:PiliPlus/plugin/pl_player/utils/fullscreen.dart';
import 'package:PiliPlus/plugin/pl_player/view/view.dart';
import 'package:PiliPlus/services/live_pip_overlay_service.dart';
import 'package:PiliPlus/services/logger.dart';
import 'package:PiliPlus/services/pip_overlay_service.dart';
import 'package:PiliPlus/services/pip_transition_coordinator.dart';
import 'package:PiliPlus/services/service_locator.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/extension/size_ext.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/image_utils.dart';
import 'package:PiliPlus/utils/max_screen_size.dart';
import 'package:PiliPlus/utils/mobile_observer.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/share_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:canvas_danmaku/danmaku_screen.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screen_brightness_platform_interface/screen_brightness_platform_interface.dart';

const baseWhite = Color(0xFFEEEEEE);

class LiveRoomPage extends StatefulWidget {
  const LiveRoomPage({super.key, this.arguments});

  final Object? arguments;

  @override
  State<LiveRoomPage> createState() => _LiveRoomPageState();
}

class _LiveRoomPageState extends State<LiveRoomPage>
    with
        WidgetsBindingObserver,
        RouteAware,
        RouteAwareMixin,
        SingleTickerProviderStateMixin,
        MedalSettingMixin,
        LiveMedalMixin {
  bool _closingFromWindowsLiveTabService = false;
  double? _windowsSidePanelWidth;
  late final TabController _windowsSideTabController;
  final TextEditingController _windowsDanmakuTextController =
      TextEditingController();
  late final FocusNode _windowsDanmakuFocusNode;
  bool _windowsDanmakuSending = false;
  bool _windowsEmotePanelVisible = false;
  WindowsNeoLiveMention? _windowsMention;

  Object? get _routeArgs => widget.arguments ?? Get.arguments;

  Map<String, dynamic> get _liveTabArgs => {
    'roomId': liveController.roomId,
    'title': liveController.title.value,
    'mediaTabType': WindowsMediaTabType.live.name,
  };

  late final fullScreenSCWidth = Pref.fullScreenSCWidth;
  PlayOwner get _playOwner => (tag: heroTag, type: null);
  final String heroTag = Utils.generateRandomString(6);
  @override
  late final LiveRoomController liveController;
  late PlPlayerController plPlayerController;
  bool get isFullScreen => plPlayerController.isFullScreen.value;
  @override
  ThemeData get pageTheme => ThemeUtils.darkTheme;
  @override
  ColorScheme get colorScheme => ThemeUtils.darkTheme.colorScheme;
  @override
  FansMedalController get medalController => liveController.medalController;

  int _liveResumeEpoch = 0;
  int _liveResumeHandledEpoch = -1;
  bool _liveRoomAway = false;
  Future<void>? _liveResumeFuture;

  // 标志位：是否正在进入 PiP 模式
  bool _isEnteringPipMode = false;

  // 标志位：本页持有的 +1 播放器引用计数是否已正式转交给直播应用内小窗
  bool _transferredPlayerRefToPip = false;

  // 标志位：三点菜单「应用内画中画」发起的 pop，一次性；由 _onPopInvokedWithResult 消费，
  // 让本次收起绕过设置开关
  bool _manualPipRequested = false;

  late final GlobalKey pageKey = GlobalKey();
  late final GlobalKey chatKey = GlobalKey();
  late final GlobalKey scKey = GlobalKey();
  late final GlobalKey playerKey = GlobalKey();

  // 归位动画进行中：页面播放器以透明占位先行布局（供量取目标矩形），
  // 恢复握手完成后亮出，期间小窗是唯一可见端
  bool _pipRestoreInFlight = false;
  int _pipRestoreRectAttempts = 0;

  bool _liveRoomUpdateScheduled = false;

  void _performUpdate() {
    if (!mounted || _liveRoomUpdateScheduled) {
      return;
    }

    _liveRoomUpdateScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _liveRoomUpdateScheduled = false;
        if (!mounted) {
          return;
        }
        setState(() {});
      })
      ..ensureVisualUpdate();
  }

  void _setPipRestoreInFlight(bool value) {
    if (_pipRestoreInFlight == value) {
      return;
    }

    _pipRestoreInFlight = value;
    _performUpdate();
  }

  // 页面根参照系：归位目标矩形以此量取，规避路由转场期间的整页偏移
  final _pageRootKey = GlobalKey();

  /// 量取页面播放器矩形（收起源矩形用全局坐标；归位目标以页面根为参照系）
  Rect? _livePlayerRect({bool relativeToPage = false}) {
    final renderObject = playerKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize ||
        // 未加载完成时播放器区是零尺寸 SizedBox.shrink,视为未量到
        renderObject.size.isEmpty) {
      return null;
    }
    if (relativeToPage) {
      final pageRenderObject = _pageRootKey.currentContext?.findRenderObject();
      if (pageRenderObject is RenderBox && pageRenderObject.attached) {
        return renderObject.localToGlobal(
              Offset.zero,
              ancestor: pageRenderObject,
            ) &
            renderObject.size;
      }
      return null;
    }
    return renderObject.localToGlobal(Offset.zero) & renderObject.size;
  }

  /// C1/C2 共用：页面就绪后量取归位目标矩形并上报协调器（最多重试 10 帧）
  void _scheduleLivePipRestoreAttach() {
    _pipRestoreRectAttempts = 0;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _attachLivePipRestore(),
    );
  }

  void _attachLivePipRestore() {
    if (!mounted || !_pipRestoreInFlight) return;
    final targetRect = _livePlayerRect(relativeToPage: true);
    if (targetRect == null && _pipRestoreRectAttempts++ < 10) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _attachLivePipRestore(),
      );
      return;
    }
    LivePipOverlayService.transition.attachRestorePage(
      targetRect: targetRect,
      onCompleted: () {
        _setPipRestoreInFlight(false);
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _windowsDanmakuFocusNode = FocusNode(
      debugLabel: 'windows-live-danmaku-input',
      onKeyEvent: _handleWindowsDanmakuKey,
    );
    addObserverMobile(this);
    final args = _routeArgs;
    if (args is Map) {
      WindowsVideoTabService.currentArguments = args;
    }

    // 解析当前请求进入的房间号
    int? currentEntryRoomId;
    if (args is Map) {
      final value = args['roomId'] ?? args['id'];
      currentEntryRoomId = value is int ? value : int.tryParse('$value');
    } else if (args is int) {
      currentEntryRoomId = args;
    }

    // 检测是否是从小窗返回（即：进入的房间正是当前小窗中的房间）
    final bool isReturningFromPip =
        currentEntryRoomId != null &&
        LivePipOverlayService.isCurrentLiveRoom(currentEntryRoomId);

    PlPlayerController? restoredPlayer;
    bool livePipRefFromPop = false;
    // 无论是否是同一个房间，既然进入了直播详情页，就关闭现有的小窗
    if (LivePipOverlayService.isInPipMode) {
      final savedLive =
          LivePipOverlayService.getSavedController<LiveRoomController>();
      livePipRefFromPop = LivePipOverlayService.consumeFromPop();
      if (WindowsVideoTabService.enabled &&
          isReturningFromPip &&
          livePipRefFromPop) {
        restoredPlayer = savedLive?.plPlayerController;
      }
      // 本页随后会新建 controller 并自开弹幕流/通知条目，旧 controller 就此退休
      LivePipOverlayService.cleanupSavedController();
      if (isReturningFromPip &&
          LivePipOverlayService.transition.phase == PipPhase.restoring) {
        // 点击展开（归位动画中）：小窗仍在飞向本页，非销毁式关闭推迟到
        // 握手完成由协调器触发 _finalizeRestore 执行；本页播放器先透明占位
        _pipRestoreInFlight = true;
        _scheduleLivePipRestoreAttach();
      } else if (isReturningFromPip) {
        LivePipOverlayService.stopLivePip(callOnClose: false, immediate: true);
      } else {
        LivePipOverlayService.stopLivePip(callOnClose: false, immediate: true);
        final savedPlayer = savedLive?.plPlayerController;
        if (savedPlayer != null) {
          if (livePipRefFromPop) {
            savedPlayer.dispose();
            if (savedPlayer.videoPlayerController != null &&
                savedPlayer.isLive) {
              savedPlayer.pause();
            }
          } else if (savedPlayer.isLive) {
            savedPlayer.pause();
          }
        }
        livePipRefFromPop = false;
      }
    }

    // 如果有视频小窗也关闭
    if (PipOverlayService.isInPipMode) {
      PipOverlayService.stopPip(
        callOnClose: false,
        immediate: true,
        releaseSavedOwner: true,
        // 仅 Pop 收起时小窗独立持有播放器计数；Push 收起时原页仍在栈内，只暂停不 dispose
        disposeSavedOwnerPlayer: PipOverlayService.isFromPop,
      );
    }

    liveController = Get.put(
      LiveRoomController(
        heroTag,
        fromPip:
            isReturningFromPip &&
            (!WindowsVideoTabService.enabled || restoredPlayer != null),
        restoredPlayer: restoredPlayer,
      ),
      tag: heroTag,
    );
    _windowsSideTabController = TabController(
      length: liveController.showSuperChat ? 3 : 2,
      vsync: this,
    );
    plPlayerController = liveController.plPlayerController
      ..addStatusLister(playerListener);
    if (livePipRefFromPop && !WindowsVideoTabService.enabled) {
      // LiveRoomController 通过 getInstance() 已记入本页 +1，
      // 归还旧 Pop 直播小窗移交的 +1 计数，防止 _playerCount 永久虚高。
      PlPlayerController.updatePlayCount();
    }
    if (WindowsVideoTabService.enabled) {
      plPlayerController.activateAsGlobal();
      WindowsVideoTabService.registerRoute(
        _liveTabArgs,
        activate: _activateWindowsLiveTab,
        deactivate: _deactivateWindowsLiveTab,
        close: _closeWindowsLiveTab,
        present: _presentWindowsLiveTab,
        muteState: plPlayerController.muted,
        setMuted: plPlayerController.setMuted,
      );
    }
    _setPlayCallBack();
    liveController.onRequestInAppPip = _enterLivePipManually;

    if (isReturningFromPip) {
      liveController.isInPipMode.value = false;
      plPlayerController
        ..isLive = true
        ..danmakuController = liveController.danmakuController;
      liveController
        ..danmakuController?.resume()
        ..startService();
    } else {
      plPlayerController.isLive = true;
      if (plPlayerController.removeSafeArea) {
        hideSystemBar();
      }
    }
  }

  void _setPlayCallBack() {
    if (WindowsVideoTabService.enabled &&
        !identical(plPlayerController, PlPlayerController.instance)) {
      return;
    }
    PlPlayerController.setPlayCallBack(
      plPlayerController.play,
      playOwner: _playOwner,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (plPlayerController.removeSafeArea) {
      padding = .zero;
    } else {
      padding = MediaQuery.viewPaddingOf(context);
    }
    final size = MediaQuery.sizeOf(context);
    maxWidth = size.width;
    maxHeight = size.height;
    isWindowMode = MaxScreenSize.isWindowMode(
      width: maxWidth * plPlayerController.uiScale,
      height: maxHeight * plPlayerController.uiScale,
    );
    isPortrait = size.isPortrait;
    plPlayerController.screenRatio = maxHeight / maxWidth;
  }

  int _onPushPopupRoute() {
    return _beginLiveRoomLeave();
  }

  Future<void> _onPopPopupRoute(int resumeEpoch) {
    return _requestLiveRoomResume(resumeEpoch);
  }

  @override
  void didPopNext() {
    if (WindowsVideoTabService.enabled &&
        WindowsVideoTabService.activeId.value ==
            WindowsVideoTabService.keyFromArgs(_liveTabArgs)) {
      plPlayerController.activateAsGlobal();
    }
    _requestLiveRoomResume(_liveResumeEpoch);
    super.didPopNext();
  }

  Future<void> _onPopNext() async {
    final resumeEpoch = _liveResumeEpoch;
    final (:shouldPlay, :needsRecovery) = _prepareLiveRoomResume();

    if (needsRecovery && !liveController.isUnstartedRoom.value) {
      await liveController.playerInit(autoplay: shouldPlay);
      if (!_canResumeLiveRoom(resumeEpoch)) return;
      plPlayerController = liveController.plPlayerController;
      liveController.isLoaded.refresh();
    }

    if (!_canResumeLiveRoom(resumeEpoch)) return;
    if (!liveController.isUnstartedRoom.value &&
        !_hasLiveRoomSource(plPlayerController)) {
      throw StateError('直播播放源恢复失败');
    }

    if (!plPlayerController.isLive) {
      plPlayerController.isLive = true;
      liveController.isLoaded.refresh();
    }
    plPlayerController.danmakuController = liveController.danmakuController;
    _setPlayCallBack();
    liveController
      ..bindNeedsPlayerInit()
      ..startService(startDM: false);

    if (liveController.isUnstartedRoom.value) {
      liveController
        ..danmakuController?.resume()
        ..startLiveMsgStream();
    } else {
      await _restoreLiveRoomPlayback(shouldPlay, resumeEpoch);
    }

    if (!_canResumeLiveRoom(resumeEpoch)) return;
    plPlayerController.addStatusLister(playerListener);
    _performUpdate();
  }

  @override
  void didPushNext() {
    _beginLiveRoomLeave();
    removeObserverMobile(this);
    plPlayerController.removeStatusLister(playerListener);
    if (WindowsVideoTabService.enabled) {
      liveController
        ..isPlaying = plPlayerController.playerStatus.isPlaying
        ..stopService();
      super.didPushNext();
      return;
    }
    // 未开播时内容就是弹幕流本身，不能随播放状态关闭
    if (liveController.isUnstartedRoom.value) {
      super.didPushNext();
      return;
    }

    if (plPlayerController.playerStatus.isPlaying &&
        !isFullScreen &&
        _shouldStartLivePip()) {
      _startLivePipIfNeeded();
    } else {
      liveController
        ..danmakuController?.clear()
        ..stopService(stopTrace: false)
        ..isPlaying = plPlayerController.playerStatus.isPlaying;
    }
    super.didPushNext();
  }

  void playerListener(PlayerStatus status) {
    if (liveController.isUnstartedRoom.value) {
      return;
    }
    if (status.isPlaying) {
      liveController
        ..danmakuController?.resume()
        ..startService();
    } else {
      liveController
        ..danmakuController?.pause()
        ..stopService();
    }
  }

  void _activateWindowsLiveTab() {
    _presentWindowsLiveTab(true, true);
  }

  void _deactivateWindowsLiveTab() {
    _presentWindowsLiveTab(false, false);
  }

  void _presentWindowsLiveTab(bool visible, bool focused) {
    if (!mounted) return;
    plPlayerController.visible = visible;
    if (focused) {
      plPlayerController.activateAsGlobal();
      _setPlayCallBack();
    }
    final tabId = WindowsVideoTabService.keyFromArgs(_liveTabArgs);
    unawaited(
      plPlayerController.setTabAudioSuppressed(
        WindowsVideoTabService.shouldSuppressTabAudio(tabId, focused),
      ),
    );
    // Visible split cells keep playing, so keep their chat and danmaku live.
    if (visible && liveController.isUnstartedRoom.value) {
      liveController.startLiveMsgStream();
    } else if (visible && plPlayerController.playerStatus.isPlaying) {
      liveController
        ..danmakuController?.resume()
        ..startService();
    } else {
      liveController.stopService();
    }
    setState(() {});
  }

  void _closeWindowsLiveTab() {
    if (!mounted) return;
    _closingFromWindowsLiveTabService = true;
    final route = ModalRoute.of(context);
    if (route != null) {
      if (route.isCurrent) {
        Navigator.of(context).maybePop();
      } else {
        Navigator.of(context).removeRoute(route);
      }
      return;
    }
    WindowsVideoTabService.unregisterRoute(
      _liveTabArgs,
      _closeWindowsLiveTab,
    );
    final player =
        WindowsVideoTabService.removePlayer<PlPlayerController>(_liveTabArgs) ??
        plPlayerController;
    videoPlayerServiceHandler?.onVideoDetailDispose(heroTag);
    player.dispose();
    Get.delete<LiveRoomController>(tag: heroTag, force: true);
  }

  @override
  void dispose() {
    if (!_transferredPlayerRefToPip &&
        _isEnteringPipMode &&
        !plPlayerController.isCloseAll &&
        LivePipOverlayService.transition.phase != PipPhase.restoring &&
        LivePipOverlayService.isCurrentOwner(liveController)) {
      // Push 收起原直播页在小窗存活期间被强行移出栈时，转交本页 +1 计数给活跃小窗
      LivePipOverlayService.adoptDetachedOwnerRef(liveController);
      _transferredPlayerRefToPip = true;
    }
    final isInLivePip =
        _transferredPlayerRefToPip ||
        LivePipOverlayService.isCurrentOwner(liveController);
    final keepWindowsTabAlive =
        WindowsVideoTabService.enabled &&
        !_closingFromWindowsLiveTabService &&
        WindowsVideoTabService.has(
          WindowsVideoTabService.keyFromArgs(_liveTabArgs),
        );
    if (!isInLivePip && !_isEnteringPipMode && !keepWindowsTabAlive) {
      videoPlayerServiceHandler?.onVideoDetailDispose(heroTag);
    }
    removeObserverMobile(this);
    if (Platform.isAndroid && !plPlayerController.setSystemBrightness) {
      ScreenBrightnessPlatform.instance.resetApplicationScreenBrightness();
    }
    if (!isInLivePip && !_isEnteringPipMode && !keepWindowsTabAlive) {
      if (identical(PlPlayerController.instance, plPlayerController)) {
        PlPlayerController.setPlayCallBack(null);
      }
    }
    plPlayerController.removeStatusLister(playerListener);
    if (liveController.onRequestInAppPip == _enterLivePipManually) {
      liveController.onRequestInAppPip = null;
    }
    if (keepWindowsTabAlive && !isInLivePip) {
      WindowsVideoTabService.keepPlayer(
        _liveTabArgs,
        plPlayerController,
        dispose: (player) => player.dispose(),
      );
    } else if (!_transferredPlayerRefToPip && !plPlayerController.isCloseAll) {
      plPlayerController.dispose();
    }
    Get.delete<LiveEmotePanelController>(tag: liveController.roomId.toString());
    for (final e in LiveContributionRankType.values) {
      Get.delete<ContributionRankController>(
        tag: '${liveController.roomId}${e.name}',
      );
    }

    WindowsVideoTabService.unregisterRoute(
      _liveTabArgs,
      _closeWindowsLiveTab,
    );

    if (!isInLivePip && !_isEnteringPipMode && !keepWindowsTabAlive) {
      Get.delete<LiveRoomController>(tag: heroTag, force: true);
    }

    _windowsSideTabController.dispose();
    _windowsDanmakuTextController.dispose();
    _windowsDanmakuFocusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final workspaceVisible =
        !WindowsVideoTabService.enabled ||
        LivePipOverlayService.isCurrentOwner(liveController) ||
        WindowsVideoTabService.isVisibleTab(
          WindowsVideoTabService.keyFromArgs(_liveTabArgs),
        );
    plPlayerController.visible = state == .resumed && workspaceVisible;
    if (plPlayerController.visible) {
      if (!plPlayerController.showDanmaku) {
        liveController
          ..refreshMsgIfNeeded()
          ..startService(startTrace: false, startDM: false);
        plPlayerController.showDanmaku = true;
      }
    } else if (!workspaceVisible || state == .paused) {
      liveController.stopService(stopTrace: false, stopDM: false);
      plPlayerController
        ..showDanmaku = false
        ..danmakuController?.clear();
    }
  }

  late double maxWidth;
  late double maxHeight;
  bool isWindowMode = false;
  late EdgeInsets padding;
  late bool isPortrait;

  WindowsNeoTokens get _windowsTokens =>
      WindowsNeoTokens.fromTheme(
        ThemeUtils.darkTheme,
        family: WindowsNeoThemeController.family.value,
        depth: WindowsNeoThemeController.depth.value,
      ).copyWith(
        background: const Color(0xFF0B0D0F),
        sidebar: const Color(0xFF101316),
        surface: const Color(0xFF14171A),
        surfaceRaised: const Color(0xFF1B1F23),
        border: const Color(0xFF343A40),
        muted: const Color(0xFF9AA4AE),
        hover: const Color(0xFF252B31),
        ink: const Color(0xFFF3F5F7),
      );

  ThemeData get _windowsLiveTheme {
    final base = WindowsNeoTheme.apply(
      ThemeUtils.darkTheme,
      family: WindowsNeoThemeController.family.value,
      depth: WindowsNeoThemeController.depth.value,
    );
    final extensions =
        base.extensions.values
            .where((item) => item is! WindowsNeoTokens)
            .toList()
          ..add(_windowsTokens);
    return base.copyWith(
      scaffoldBackgroundColor: _windowsTokens.background,
      canvasColor: _windowsTokens.surface,
      dividerColor: _windowsTokens.border,
      colorScheme: base.colorScheme.copyWith(
        primary: _windowsTokens.accent,
        surface: _windowsTokens.surface,
        onSurface: _windowsTokens.ink,
        outline: _windowsTokens.border,
      ),
      extensions: extensions,
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (plPlayerController.isPipMode) {
      child = videoPlayerPanel(
        isFullScreen,
        width: maxWidth,
        height: maxHeight,
        isPipMode: true,
        needDm: !plPlayerController.pipNoDanmaku,
      );
    } else if (WindowsVideoTabService.enabled) {
      // The media-tab host already puts inactive tabs in Offstage. Keeping the
      // live page mounted avoids detaching and recreating the Windows video
      // surface on every ordinary tab switch.
      child = childWhenWindowsNeo;
    } else {
      child = childWhenDisabled;
    }
    if (plPlayerController.keyboardControl) {
      child = PlayerFocus(
        plPlayerController: plPlayerController,
        onSendDanmaku: WindowsVideoTabService.enabled && !isFullScreen
            ? _focusWindowsDanmaku
            : liveController.onSendDanmaku,
        onRefresh: liveController.queryLiveUrl,
        shouldIgnoreShortcuts: () => _windowsDanmakuFocusNode.hasFocus,
        child: child,
      );
    }
    // 页面根参照系：归位目标矩形以此量取
    return KeyedSubtree(
      key: _pageRootKey,
      child: Theme(
        data: WindowsVideoTabService.enabled
            ? _windowsLiveTheme
            : ThemeUtils.darkTheme,
        child: child,
      ),
    );
  }

  Widget get childWhenWindowsNeo => Obx(() {
    final fullScreen = isFullScreen || plPlayerController.isDesktopPip;
    return Scaffold(
      backgroundColor: _windowsTokens.background,
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          if (fullScreen) {
            return ColoredBox(
              color: Colors.black,
              child: SizedBox.expand(
                child: videoPlayerPanel(
                  true,
                  width: width,
                  height: height,
                ),
              ),
            );
          }
          final useSidePanel = WindowsNeoVideoLayout.useSidePanel(
            width,
            height,
          );
          return Column(
            children: [
              SizedBox(
                height: 56,
                child: _buildAppBar(
                  false,
                  automaticallyImplyLeading: false,
                  backgroundColor: _windowsTokens.surface,
                ),
              ),
              Divider(height: 1, color: _windowsTokens.border),
              Expanded(
                child: useSidePanel
                    ? _buildWindowsWideLayout(width, height - 57)
                    : _buildWindowsCompactLayout(width, height - 57),
              ),
            ],
          );
        },
      ),
    );
  });

  Widget _buildWindowsWideLayout(double width, double height) {
    final sideWidth = WindowsNeoVideoLayout.sidePanelWidth(
      width,
      visible: true,
      preferredWidth: _windowsSidePanelWidth,
    );
    final playerWidth = width - sideWidth - 6;
    return Row(
      children: [
        _buildWindowsSidePanelResizeHandle(width, sideWidth),
        SizedBox(
          width: playerWidth,
          height: height,
          child: ColoredBox(
            color: Colors.black,
            child: _buildWindowsMediaStage(
              width: playerWidth,
              height: height,
            ),
          ),
        ),
        SizedBox(
          width: sideWidth,
          height: height,
          child: _buildWindowsSidePanel(),
        ),
      ],
    );
  }

  Widget _buildWindowsSidePanelResizeHandle(double width, double sideWidth) =>
      MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: (details) {
            setState(() {
              _windowsSidePanelWidth =
                  WindowsNeoVideoLayout.clampSidePanelWidth(
                    sideWidth - details.delta.dx,
                    width,
                  );
            });
          },
          child: SizedBox(
            width: 6,
            child: Center(
              child: Container(width: 1, color: _windowsTokens.border),
            ),
          ),
        ),
      );

  Widget _buildWindowsCompactLayout(double width, double height) {
    final playerHeight = WindowsNeoVideoLayout.compactPlayerHeight(
      width,
      height,
    );
    return Column(
      children: [
        SizedBox(
          width: width,
          height: playerHeight,
          child: ColoredBox(
            color: Colors.black,
            child: _buildWindowsMediaStage(
              width: width,
              height: playerHeight,
            ),
          ),
        ),
        Divider(height: 1, color: _windowsTokens.border),
        Expanded(child: _buildWindowsSidePanel()),
      ],
    );
  }

  Widget _buildWindowsSidePanel() {
    final showSuperChat = liveController.showSuperChat;
    final darkPanel = switch (_windowsTokens.family) {
      WindowsNeoThemeFamily.ark ||
      WindowsNeoThemeFamily.exAstris ||
      WindowsNeoThemeFamily.corporate => true,
      _ => false,
    };
    final panelForeground = darkPanel ? Colors.white : _windowsTokens.ink;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: darkPanel
            ? _windowsTokens.chromeSurface
            : _windowsTokens.surface,
        border: Border(
          left: BorderSide(
            color: darkPanel
                ? Colors.white.withValues(alpha: 0.14)
                : _windowsTokens.border.withValues(alpha: 0.72),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.34),
            blurRadius: 18,
            offset: const Offset(-4, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: TabBar(
              controller: _windowsSideTabController,
              tabs: [
                const Tab(text: '\u804a\u5929'),
                if (showSuperChat)
                  Tab(
                    child: Obx(() {
                      final count = liveController.superChatMsg.length;
                      return Text(count == 0 ? 'SC' : 'SC $count');
                    }),
                  ),
                const Tab(text: '\u8d21\u732e\u699c'),
              ],
              dividerColor: Colors.transparent,
              dividerHeight: 0,
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorPadding: const EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 5,
              ),
              indicator: WindowsNeoTabIndicator(
                tokens: _windowsTokens,
                width: 30,
              ),
              labelStyle: const TextStyle(fontWeight: FontWeight.w700),
              labelColor: panelForeground,
              unselectedLabelColor: darkPanel
                  ? Colors.white.withValues(alpha: 0.62)
                  : _windowsTokens.muted,
              overlayColor: WidgetStatePropertyAll(
                _windowsTokens.hover.withValues(alpha: 0.7),
              ),
            ),
          ),
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: _windowsTokens.border.withValues(alpha: 0.68),
              borderRadius: BorderRadius.zero,
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _windowsSideTabController,
              children: [
                _buildWindowsChatPanel(),
                if (showSuperChat)
                  SuperChatPanel(
                    key: scKey,
                    controller: liveController,
                  ),
                Obx(() {
                  liveController.isLoaded.value;
                  final ruid = liveController.ruid;
                  if (ruid == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return ContributionRankPanel(
                    key: ValueKey('${liveController.roomId}-$ruid'),
                    roomId: liveController.roomId,
                    ruid: ruid,
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWindowsMediaStage({
    required double width,
    required double height,
  }) => AnimatedBuilder(
    animation: _windowsSideTabController,
    child: videoPlayerPanel(false, width: width, height: height),
    builder: (context, player) => WindowsNeoMediaStage(
      mode: WindowsNeoStageMode.live,
      scene: WindowsNeoStageScene.live,
      stateLabel: liveController.showSuperChat ? 'CHAT / SC' : 'CHAT',
      stateIndex: _windowsSideTabController.index,
      child: player!,
    ),
  );

  Widget _buildWindowsChatPanel() => Column(
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final emotePanelHeight = min(380.0, constraints.maxHeight - 8);
            return Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: LiveRoomChatPanel(
                    key: chatKey,
                    isPP: false,
                    liveRoomController: liveController,
                    hideSuperChat: true,
                    onAtUser: _onAtUser,
                  ),
                ),
                if (_windowsEmotePanelVisible && emotePanelHeight > 0)
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 0,
                    height: emotePanelHeight,
                    child: _buildWindowsEmotePanel(),
                  ),
              ],
            );
          },
        ),
      ),
      _buildWindowsInlineInput(),
    ],
  );

  Widget videoPlayerPanel(
    bool isFullScreen, {
    required double width,
    required double height,
    bool isPipMode = false,
    Color fill = Colors.black,
    Alignment alignment = Alignment.center,
    bool needDm = true,
  }) {
    if (liveController.enableFSSC &&
        !isFullScreen &&
        !plPlayerController.isDesktopPip) {
      liveController.fsSC.value = null;
    }
    liveController.isFullScreen = isFullScreen;
    Widget player = Obx(
      key: playerKey,
      () {
        if (liveController.isUnstartedRoom.value) {
          return _unstartedPanel(width);
        }
        if (liveController.isLoaded.value && plPlayerController.isLive) {
          final roomInfoH5 = liveController.roomInfoH5.value;
          return PLVideoPlayer(
            maxWidth: width,
            maxHeight: height,
            isPipMode: isPipMode,
            fill: fill,
            alignment: alignment,
            plPlayerController: plPlayerController,
            headerControl: LiveHeaderControl(
              key: liveController.headerKey,
              title: roomInfoH5?.roomInfo?.title,
              upName: roomInfoH5?.anchorInfo?.baseInfo?.uname,
              plPlayerController: plPlayerController,
              onSendDanmaku: WindowsVideoTabService.enabled && !isFullScreen
                  ? _focusWindowsDanmaku
                  : liveController.onSendDanmaku,
              onPlayAudio: liveController.queryLiveUrl,
              isPortrait: isPortrait,
              liveController: liveController,
              onlineWidget: onlineWidget,
            ),
            bottomControl: BottomControl(
              plPlayerController: plPlayerController,
              liveRoomCtr: liveController,
              onRefresh: liveController.queryLiveUrl,
            ),
            danmuWidget: !needDm
                ? null
                : LiveDanmaku(
                    liveRoomController: liveController,
                    plPlayerController: plPlayerController,
                    isFullScreen: isFullScreen,
                    isPipMode: plPlayerController.isDesktopPip || isPipMode,
                    size: Size(width, height),
                  ),
          );
        }
        return const SizedBox.shrink();
      },
    );
    if (liveController.showSuperChat &&
        liveController.enableFSSC &&
        (isFullScreen || plPlayerController.isDesktopPip)) {
      player = Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: player),
          if (kDebugMode) ...[
            Positioned(
              top: 50,
              right: 0,
              child: TextButton(
                onPressed: () {
                  final item = SuperChatItem.random;
                  liveController
                    ..fsSC.value = item
                    ..addDm(item);
                },
                child: const Text('add superchat'),
              ),
            ),
            Positioned(
              right: 0,
              top: 90,
              child: TextButton(
                onPressed: () {
                  liveController.fsSC.value = null;
                },
                child: const Text('remove superchat'),
              ),
            ),
          ],
          Positioned(
            left: padding.left + 25,
            bottom: 25,
            width: fullScreenSCWidth,
            child: Obx(() {
              final item = liveController.fsSC.value;
              if (item == null) {
                return const SizedBox.shrink();
              }
              try {
                Widget child = ExtraHitTestStack(
                  key: ValueKey(item.id),
                  clipBehavior: Clip.none,
                  children: [
                    SuperChatCard(
                      item: item,
                      onRemove: () => liveController.fsSC.value = null,
                      onReport: () => liveController.reportSC(item),
                    ),
                    Positioned(
                      right: -6,
                      top: -6,
                      child: iconButton(
                        size: 24,
                        iconSize: 14,
                        bgColor: const Color(0xEEFFFFFF),
                        iconColor: Colors.black54,
                        icon: const Icon(Icons.clear),
                        onPressed: () => liveController.fsSC.value = null,
                      ),
                    ),
                  ],
                );
                if (liveController.fsSCOpacity != 1.0) {
                  child = Opacity(
                    opacity: liveController.fsSCOpacity,
                    child: child,
                  );
                }
                if (liveController.fsSCScale != 1.0) {
                  child = Transform.scale(
                    alignment: .bottomLeft,
                    scale: liveController.fsSCScale,
                    child: child,
                  );
                }
                return child;
              } catch (_) {
                if (kDebugMode) rethrow;
                return const SizedBox.shrink();
              }
            }),
          ),
        ],
      );
    }
    final Widget result = popScope(
      canPop: _canPopPage,
      onPopInvokedWithResult: _onPopInvokedWithResult,
      child: player,
    );
    // 归位动画中：透明占位参与布局（供量取目标矩形）但不可见不可点，
    // 小窗是唯一可见端，恢复握手完成后亮出
    return _pipRestoreInFlight
        ? IgnorePointer(child: Opacity(opacity: 0, child: result))
        : result;
  }

  Widget _unstartedPanel(double width) {
    return Obx(() {
      final cover = liveController.roomInfoH5.value?.roomInfo?.cover;
      return Stack(
        fit: StackFit.expand,
        children: [
          if (cover != null && cover.isNotEmpty)
            CachedNetworkImage(
              fit: BoxFit.cover,
              memCacheWidth: width.cacheSize(context),
              imageUrl: ImageUtils.safeThumbnailUrl(cover),
              placeholder: (_, _) => const SizedBox.shrink(),
              errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black),
            )
          else
            Image.asset(
              Assets.livingBackground,
              fit: BoxFit.cover,
              cacheWidth: width.cacheSize(context),
            ),
          const ColoredBox(color: Color(0x66000000)),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    liveController.title.value,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, color: baseWhite),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    liveController.isRoundRoom ? '直播未开始 轮播中' : '直播未开始',
                    style: const TextStyle(fontSize: 13, color: baseWhite),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }

  // 本页能否被 pop 收起：popScope 的 canPop 与手动小窗入口共用同一判定
  bool get _canPopPage => liveController.canPopPage;

  void _onPopInvokedWithResult(bool didPop, Object? result) {
    if (plPlayerController.isCloseAll) {
      _manualPipRequested = false;
      return;
    }
    if (didPop) {
      final manual = _manualPipRequested;
      _manualPipRequested = false;
      _startLivePipIfNeeded(fromPop: true, manual: manual);
    } else {
      // pop 被拦下，手动小窗的一次性豁免不能留给下一次普通返回
      _manualPipRequested = false;
    }
    plPlayerController.onPopInvokedWithResult(
      didPop,
      result,
      pauseOnPop: !_isEnteringPipMode,
    );
  }

  /// 三点菜单「应用内画中画」：不依赖设置开关，把当前直播临时收进小窗。
  /// 复用返回键收起路径（pop → _onPopInvokedWithResult → _startLivePipIfNeeded），
  /// 只是提前把条件凑齐：全屏的先退全屏、暂停的先续播、嵌套页先静默移除
  Future<void> _enterLivePipManually() async {
    if (!mounted || _isEnteringPipMode || _manualPipRequested) {
      return;
    }
    if (plPlayerController.isFullScreen.value) {
      // 全屏时返回键语义是"退出全屏"，页面本就不能被 pop；且直接 pop 会把
      // 播放器单例的 isFullScreen 留在 true、方向也不复位。先退回半屏再走正常流程
      final rectBeforeExit = _livePlayerRect();
      await plPlayerController.triggerFullScreen(status: false);
      if (!mounted) {
        return;
      }
      // 退出全屏会切到半屏的布局分支（与方向是否变化无关），布局落定前
      // _livePlayerRect() 量的还是全屏时的整屏位置，收起动画会从整屏开始。
      // 以播放器矩形变化为落定信号；不能拿 MediaQuery.size 当信号——
      // 移动端退全屏只是隐藏系统栏，size 并不变
      // 量不到基线矩形（播放器未就绪，收起本来也不会有动画）时不必等
      await PipOverlayService.awaitLayoutSettled(
        () => rectBeforeExit == null || _livePlayerRect() != rectBeforeExit,
      );
      if (!mounted) {
        return;
      }
    }
    if (plPlayerController.videoController != null &&
        !plPlayerController.playerStatus.isPlaying) {
      // 手动进小窗是明确的播放意图
      await plPlayerController.play();
      if (!mounted) {
        return;
      }
    }
    if (!_canPopPage || !_shouldStartLivePip(manual: true)) {
      SmartDialog.showToast('当前无法进入小窗');
      return;
    }
    if (WindowsVideoTabService.enabled) {
      // Transfer the detached player before closing its tab. The root
      // navigator owns the workspace, so it must stay on screen.
      _startLivePipIfNeeded(fromPop: true, manual: true);
      if (!_isEnteringPipMode) {
        SmartDialog.showToast('当前无法进入小窗');
        return;
      }
      WindowsVideoTabService.close(
        WindowsVideoTabService.keyFromArgs(_liveTabArgs),
      );
      // Tab deactivation stopped the room services. The overlay needs them.
      liveController.startService();
      return;
    }
    if (PipOverlayService.removeNestedVideoLikeRoutesBelow(context) > 0) {
      // 被移除的页面要到下一帧才卸载并归还各自的播放器计数；等它们落地再 pop，
      // 否则小窗按 X 关闭时计数未归零、播放器不会真正销毁
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) {
        return;
      }
    }
    _manualPipRequested = true;
    Get.back();
  }

  /// [manual] 为三点菜单手动触发：不受设置开关约束
  bool _shouldStartLivePip({bool manual = false}) {
    if (!manual && !Pref.enableInAppPip) {
      return false;
    }
    if (LivePipOverlayService.isInPipMode) {
      return false;
    }
    if (plPlayerController.isDesktopPip || plPlayerController.isPipMode) {
      return false;
    }
    if (!plPlayerController.isLive) {
      return false;
    }
    if (plPlayerController.videoPlayerController == null) {
      return false;
    }
    // 如果即将进入听视频界面，不开启小窗(没啥用，直播间没有相关入口，但还是留着吧？)
    if (Get.currentRoute == '/audio') {
      return false;
    }
    return true;
  }

  void _startLivePipIfNeeded({bool fromPop = false, bool manual = false}) {
    if (!_shouldStartLivePip(manual: manual)) {
      return;
    }
    // 设置小窗模式标志
    liveController.isInPipMode.value = true;
    _isEnteringPipMode = true;
    // 继续播放直播消息
    liveController.startLiveMsgStream();

    try {
      LivePipOverlayService.startLivePip(
        context: context,
        heroTag: heroTag,
        roomId: liveController.roomId,
        plPlayerController: plPlayerController,
        controller: liveController,
        // 收起动画源矩形：页面播放器当前屏幕位置；量取失败则无动画直接出现
        sourceRect: _livePlayerRect(),
        fromPop: fromPop,
        onClose: () {
          _isEnteringPipMode = false;
          liveController.isInPipMode.value = false;
          _handleLivePipCloseCleanup();
        },
        onReturn: () {
          _isEnteringPipMode = false;
          if (WindowsVideoTabService.enabled) {
            // Return into the workspace tab instead of a standalone page.
            final args = {
              'roomId': liveController.roomId,
              'fromPip': true,
              'mediaTabType': WindowsWorkspaceTabType.live.name,
            };
            WindowsVideoTabService.upsert(
              args,
              type: WindowsWorkspaceTabType.live,
            );
            WindowsVideoTabService.showHost();
            final tabId = WindowsVideoTabService.keyFromArgs(args);
            if (tabId.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                WindowsVideoTabService.select(tabId);
              });
            }
            return;
          }
          Get.toNamed(
            '/liveRoom',
            arguments: {
              'roomId': liveController.roomId,
              'fromPip': true,
            },
          );
        },
      );
      if (fromPop && LivePipOverlayService.isCurrentOwner(liveController)) {
        _transferredPlayerRefToPip = true;
      }
    } catch (e) {
      // PiP 启动失败，重置状态
      _isEnteringPipMode = false;
      _transferredPlayerRefToPip = false;
      liveController.isInPipMode.value = false;
      logger.e('Failed to start live PiP: $e');
    }
  }

  void _handleLivePipCloseCleanup() {
    if (plPlayerController.isCloseAll) {
      return;
    }
    if (mounted && !_transferredPlayerRefToPip) {
      // Push 收起原直播页仍在栈内，仅暂停并记录暂停意图，不得销毁其计数与 controller
      liveController.isPlaying = false;
      plPlayerController.pause();
      return;
    }
    // 路由 pop 时 onClose 已因 isInPipMode 跳过清理，下方 Get.delete 对已
    // 注销实例是空操作，弹幕流与计时器需在此显式关闭
    liveController.disposeAfterPip();
    videoPlayerServiceHandler?.onVideoDetailDispose(heroTag);
    if (Platform.isAndroid && !plPlayerController.setSystemBrightness) {
      ScreenBrightnessPlatform.instance.resetApplicationScreenBrightness();
    }
    if (identical(PlPlayerController.instance, plPlayerController)) {
      PlPlayerController.setPlayCallBack(null);
    }
    plPlayerController
      ..removeStatusLister(playerListener)
      ..dispose();
    if (plPlayerController.videoPlayerController != null &&
        plPlayerController.isLive) {
      plPlayerController.pause();
    }

    // 彻底清理永久控制器
    Get.delete<LiveRoomController>(tag: heroTag, force: true);
  }

  int _beginLiveRoomLeave() {
    if (!_liveRoomAway) {
      _liveRoomAway = true;
      _liveResumeEpoch += 1;
      liveController.isPlaying = plPlayerController.playerStatus.isPlaying;
    }
    return _liveResumeEpoch;
  }

  bool _canResumeLiveRoom(int resumeEpoch) {
    return mounted &&
        resumeEpoch == _liveResumeEpoch &&
        (ModalRoute.of(context)?.isCurrent ?? false);
  }

  Future<void> _requestLiveRoomResume(int resumeEpoch) {
    if (!_canResumeLiveRoom(resumeEpoch)) {
      return Future<void>.value();
    }
    if (_liveResumeHandledEpoch == resumeEpoch) {
      return _liveResumeFuture ?? Future<void>.value();
    }

    _liveResumeHandledEpoch = resumeEpoch;
    _liveRoomAway = false;
    final previousResume = _liveResumeFuture;

    final resumeFuture = Future<void>.microtask(() async {
      try {
        if (previousResume != null) {
          await previousResume;
        }
        if (!_canResumeLiveRoom(resumeEpoch)) return;

        removeObserverMobile(this);
        addObserverMobile(this);
        plPlayerController.removeStatusLister(playerListener);

        await _onPopNext();
      } catch (error, stackTrace) {
        logger.e(
          'Failed to resume live room: $error\n$stackTrace',
        );
        if (_canResumeLiveRoom(resumeEpoch)) {
          SmartDialog.showToast('直播恢复失败，请退出直播间后重试');
        }
      }
    });

    _liveResumeFuture = resumeFuture;
    return resumeFuture;
  }

  bool _hasLiveRoomSource(PlPlayerController player) {
    return (WindowsVideoTabService.enabled ||
            identical(player, PlPlayerController.instance)) &&
        player.videoPlayerController != null &&
        player.isLive &&
        player.roomId == liveController.roomId &&
        player.cid == null &&
        player.dataStatus.value == DataStatus.loaded;
  }

  bool _reconcilePipOnResume() {
    _isEnteringPipMode = false;
    _transferredPlayerRefToPip = false;
    liveController.isInPipMode.value = false;

    if (PipOverlayService.isInPipMode) {
      PipOverlayService.stopPip(
        callOnClose: true,
        immediate: true,
      );
    }

    if (!LivePipOverlayService.isInPipMode) {
      if (_pipRestoreInFlight) {
        _setPipRestoreInFlight(false);
      }
      return false;
    }

    final sameRoom =
        LivePipOverlayService.currentRoomId == liveController.roomId;
    final sameSource = _hasLiveRoomSource(
      liveController.plPlayerController,
    );

    if (sameRoom && sameSource) {
      if (LivePipOverlayService.consumeFromPop() &&
          !WindowsVideoTabService.enabled) {
        PlPlayerController.updatePlayCount();
      }
      if (!_pipRestoreInFlight ||
          LivePipOverlayService.transition.phase != PipPhase.restoring) {
        if (LivePipOverlayService.transition.beginRestore()) {
          _setPipRestoreInFlight(true);
          _scheduleLivePipRestoreAttach();
        } else {
          LivePipOverlayService.stopLivePip(
            callOnClose: false,
            immediate: true,
          );
          if (_pipRestoreInFlight) {
            _setPipRestoreInFlight(false);
          }
        }
      }
      return true;
    }

    final savedController =
        LivePipOverlayService.getSavedController<LiveRoomController>();
    LivePipOverlayService.stopLivePip(
      callOnClose: !identical(savedController, liveController),
      immediate: true,
    );
    if (_pipRestoreInFlight) {
      _setPipRestoreInFlight(false);
    }
    return false;
  }

  ({bool shouldPlay, bool needsRecovery}) _prepareLiveRoomResume() {
    final ownerBeforeCleanup = PlPlayerController.playOwner;
    final bool shouldPlay =
        !liveController.isUnstartedRoom.value &&
        (liveController.isPlaying ?? plPlayerController.playerStatus.isPlaying);

    final restoringSameRoomPip = _reconcilePipOnResume();
    plPlayerController = liveController.plPlayerController;

    final bool needsRecovery =
        !_hasLiveRoomSource(plPlayerController) ||
        (ownerBeforeCleanup != null &&
            ownerBeforeCleanup != _playOwner &&
            !restoringSameRoomPip);

    if (needsRecovery) {
      liveController.isReturningFromPip = false;
    }

    return (
      shouldPlay: shouldPlay,
      needsRecovery: needsRecovery,
    );
  }

  Future<void> _restoreLiveRoomPlayback(
    bool shouldPlay,
    int resumeEpoch,
  ) async {
    if (!_canResumeLiveRoom(resumeEpoch)) return;

    final player = plPlayerController;
    final isPlaying =
        player.videoPlayerController?.state.playing ??
        player.playerStatus.isPlaying;

    if (shouldPlay) {
      if (!isPlaying) {
        await player.play();
      }
      if (!_canResumeLiveRoom(resumeEpoch)) return;
      liveController
        ..danmakuController?.resume()
        ..startLiveMsgStream();
    } else {
      if (isPlaying) {
        await player.pause();
      }
      if (!_canResumeLiveRoom(resumeEpoch)) return;
      liveController
        ..danmakuController?.pause()
        ..stopLiveMsgStream();
    }
  }

  Widget get childWhenDisabled {
    return Obx(() {
      final isFullScreen = this.isFullScreen || plPlayerController.isDesktopPip;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          const SizedBox.expand(child: ColoredBox(color: Colors.black)),
          if (!isFullScreen)
            Obx(
              () {
                final appBackground =
                    liveController.roomInfoH5.value?.roomInfo?.appBackground;
                Widget child;
                if (appBackground != null && appBackground.isNotEmpty) {
                  child = CachedNetworkImage(
                    fit: BoxFit.cover,
                    width: maxWidth,
                    height: maxHeight,
                    gaplessPlayback: true,
                    memCacheWidth: maxWidth.cacheSize(context),
                    imageUrl: ImageUtils.safeThumbnailUrl(appBackground),
                    placeholder: (_, _) => const SizedBox.shrink(),
                  );
                } else {
                  child = Image.asset(
                    Assets.livingBackground,
                    fit: BoxFit.cover,
                    width: maxWidth,
                    height: maxHeight,
                    gaplessPlayback: true,
                    cacheWidth: maxWidth.cacheSize(context),
                  );
                }
                return Positioned.fill(
                  child: Opacity(opacity: 0.6, child: child),
                );
              },
            ),
          ScaffoldLayout(
            appBar: isWindowMode && isFullScreen && !isPortrait
                ? null
                : _buildAppBar(isFullScreen),
            body: isPortrait
                ? Obx(
                    () {
                      if (liveController.isPortrait.value) {
                        return _buildPP(isFullScreen);
                      }
                      return _buildPH(isFullScreen);
                    },
                  )
                : _buildBodyH(isFullScreen),
          ),
        ],
      );
    });
  }

  Widget _buildPH(bool isFullScreen) {
    final height = maxWidth / Style.aspectRatio16x9;
    final videoHeight = isFullScreen
        ? maxHeight - (isWindowMode && !isPortrait ? 0 : padding.top)
        : height;
    final bottomHeight = maxHeight - padding.top - height - kToolbarHeight;
    return Column(
      children: [
        SizedBox(
          width: maxWidth,
          height: videoHeight,
          child: videoPlayerPanel(
            isFullScreen,
            width: maxWidth,
            height: videoHeight,
          ),
        ),
        Offstage(
          offstage: isFullScreen,
          child: SizedBox(
            width: maxWidth,
            height: max(0, bottomHeight),
            child: _buildBottomWidget,
          ),
        ),
      ],
    );
  }

  Widget _buildPP(bool isFullScreen) {
    final bottomHeight = 70 + padding.bottom;
    final videoHeight = isFullScreen
        ? maxHeight - (isWindowMode && !isPortrait ? 0 : padding.top)
        : maxHeight - bottomHeight;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          bottom: isFullScreen ? 0 : bottomHeight,
          child: videoPlayerPanel(
            width: maxWidth,
            height: videoHeight,
            isFullScreen,
            needDm: isFullScreen,
            alignment: isFullScreen ? Alignment.center : Alignment.topCenter,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 55 + bottomHeight,
          height: maxHeight * 0.32,
          child: Offstage(
            offstage: isFullScreen,
            child: _buildChatWidget(true),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: bottomHeight,
          child: Offstage(
            offstage: isFullScreen,
            child: _buildInputWidget,
          ),
        ),
      ],
    );
  }

  Widget get onlineWidget => GestureDetector(
    onTap: _showRank,
    child: Obx(() {
      if (liveController.onlineCount.value case final onlineCount?) {
        return Text(
          '高能观众($onlineCount)',
          style: const TextStyle(fontSize: 12, color: Colors.white),
        );
      }
      return const SizedBox.shrink();
    }),
  );

  void _showRank() {
    if (liveController.ruid case final ruid?) {
      final resumeEpoch = _onPushPopupRoute();
      final heightFactor = PlatformUtils.isMobile && !isPortrait ? 1.0 : 0.7;
      showModalBottomSheet(
        context: context,
        useSafeArea: true,
        clipBehavior: .hardEdge,
        isScrollControlled: true,
        constraints: const BoxConstraints(maxWidth: 450),
        builder: (context) => FractionallySizedBox(
          widthFactor: 1.0,
          heightFactor: heightFactor,
          child: ContributionRankPanel(
            ruid: ruid,
            roomId: liveController.roomId,
          ),
        ),
      ).whenComplete(() => _onPopPopupRoute(resumeEpoch));
    }
  }

  PreferredSizeWidget _buildAppBar(
    bool isFullScreen, {
    bool automaticallyImplyLeading = true,
    Color backgroundColor = Colors.transparent,
  }) {
    return AppBar(
      primary: !plPlayerController.removeSafeArea,
      toolbarHeight: isFullScreen ? 0 : null,
      automaticallyImplyLeading: automaticallyImplyLeading,
      backgroundColor: backgroundColor,
      foregroundColor: Colors.white,
      titleTextStyle: const TextStyle(color: Colors.white),
      title: isFullScreen || plPlayerController.isDesktopPip
          ? null
          : Obx(
              () {
                RoomInfoH5Data? roomInfoH5 = liveController.roomInfoH5.value;
                if (roomInfoH5 == null) {
                  return const SizedBox.shrink();
                }
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () =>
                      Get.toNamed('/member?mid=${roomInfoH5.roomInfo?.uid}'),
                  child: Row(
                    spacing: 10,
                    mainAxisSize: .min,
                    children: [
                      NetworkImgLayer(
                        width: 34,
                        height: 34,
                        type: .avatar,
                        src: roomInfoH5.anchorInfo!.baseInfo!.face,
                      ),
                      Flexible(
                        child: Column(
                          spacing: 1,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              spacing: 10,
                              mainAxisSize: .min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Flexible(
                                  child: Text(
                                    roomInfoH5.anchorInfo!.baseInfo!.uname!,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                onlineWidget,
                              ],
                            ),
                            Row(
                              spacing: 10,
                              mainAxisSize: .min,
                              children: [
                                liveController.watchedWidget,
                                liveController.timeWidget,
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
      actions: [
        // IconButton(
        //   tooltip: '刷新',
        //   onPressed: liveController.queryLiveUrl,
        //   icon: const Icon(Icons.refresh, size: 20),
        // ),
        StaticPopupMenuButton(
          icon: const Icon(Icons.more_vert, size: 20),
          itemBuilder: (BuildContext context) {
            final liveUrl =
                'https://live.bilibili.com/${liveController.roomId}';
            return [
              PopupMenuItem(
                onTap: () => Utils.copyText(liveUrl),
                child: const Row(
                  spacing: 10,
                  mainAxisSize: .min,
                  children: [
                    Icon(Icons.copy, size: 19),
                    Text('复制链接'),
                  ],
                ),
              ),
              if (PlatformUtils.isMobile)
                PopupMenuItem(
                  onTap: () => ShareUtils.shareText(liveUrl),
                  child: const Row(
                    spacing: 10,
                    mainAxisSize: .min,
                    children: [
                      Icon(Icons.share, size: 19),
                      Text('分享直播间'),
                    ],
                  ),
                ),
              PopupMenuItem(
                onTap: () => PageUtils.inAppWebview(liveUrl, off: true),
                child: const Row(
                  spacing: 10,
                  mainAxisSize: .min,
                  children: [
                    Icon(Icons.open_in_browser, size: 19),
                    Text('浏览器打开'),
                  ],
                ),
              ),
              if (liveController.roomInfoH5.value != null)
                PopupMenuItem(
                  onTap: () {
                    try {
                      RoomInfoH5Data roomInfo =
                          liveController.roomInfoH5.value!;
                      PageUtils.pmShare(
                        this.context,
                        content: {
                          "cover": roomInfo.roomInfo!.cover!,
                          "sourceID": liveController.roomId.toString(),
                          "title": roomInfo.roomInfo!.title!,
                          "url": liveUrl,
                          "authorID": roomInfo.roomInfo!.uid.toString(),
                          "source": "直播",
                          "desc": roomInfo.roomInfo!.title!,
                          "author": roomInfo.anchorInfo!.baseInfo!.uname,
                        },
                      );
                    } catch (e) {
                      SmartDialog.showToast(e.toString());
                    }
                  },
                  child: const Row(
                    spacing: 10,
                    mainAxisSize: .min,
                    children: [
                      Icon(Icons.forward_to_inbox, size: 19),
                      Text('分享至消息'),
                    ],
                  ),
                ),
            ];
          },
        ),
      ],
    );
  }

  Widget _buildBodyH(bool isFullScreen) {
    double videoWidth =
        clampDouble(maxHeight / maxWidth * 1.08, 0.56, 0.7) * maxWidth;
    final rightWidth = min(400.0, maxWidth - videoWidth - padding.horizontal);
    videoWidth = maxWidth - rightWidth - padding.horizontal;
    final videoHeight = maxHeight - padding.top - kToolbarHeight;
    final width = isFullScreen ? maxWidth : videoWidth;
    final height = isFullScreen
        ? maxHeight - (isWindowMode && !isPortrait ? 0 : padding.top)
        : videoHeight;
    return Padding(
      padding: isFullScreen
          ? EdgeInsets.zero
          : EdgeInsets.only(left: padding.left, right: padding.right),
      child: Row(
        children: [
          Container(
            width: width,
            height: height,
            // 全屏时容器已经铺满，再留 padding.bottom 会顶掉一截视频高度，
            // 表现为底部一条黑边（顶部没有）。全屏应直接铺到边缘。
            margin: isFullScreen
                ? EdgeInsets.zero
                : EdgeInsets.only(bottom: padding.bottom),
            child: videoPlayerPanel(
              isFullScreen,
              fill: Colors.transparent,
              width: width,
              height: height,
            ),
          ),
          Offstage(
            offstage: isFullScreen,
            child: SizedBox(
              width: rightWidth,
              height: videoHeight,
              child: _buildBottomWidget,
            ),
          ),
        ],
      ),
    );
  }

  Widget get _buildBottomWidget => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: _buildChatWidget()),
      _buildInputWidget,
    ],
  );

  Widget _buildChatWidget([bool isPP = false]) {
    Widget chat() => LiveRoomChatPanel(
      key: chatKey,
      isPP: isPP,
      onAtUser: _onAtUser,
      liveRoomController: liveController,
    );
    return Padding(
      padding: .only(bottom: 12, top: isPortrait ? 12 : 0),
      child: liveController.showSuperChat
          ? PageView(
              key: pageKey,
              controller: liveController.pageController,
              physics: tabBarScrollPhysics,
              onPageChanged: liveController.pageIndex.call,
              horizontalDragGestureRecognizer:
                  CustomHorizontalDragGestureRecognizer.new,
              children: [
                KeepAliveWrapper(child: chat()),
                SuperChatPanel(
                  key: scKey,
                  controller: liveController,
                ),
              ],
            )
          : chat(),
    );
  }

  void _onAtUser(DanmakuMsg item) {
    // Neo keeps the composer in the side panel; the mobile layouts and
    // fullscreen still use the upstream send sheet.
    if (WindowsVideoTabService.enabled && !isFullScreen) {
      _insertWindowsMention(item);
    } else {
      liveController.onAtUser(item);
    }
  }

  void _insertWindowsMention(DanmakuMsg item) {
    final mention = WindowsNeoLiveMention(
      name: item.name,
      mid: int.tryParse(item.extra.mid.toString()) ?? 0,
      dmid: item.extra.id.toString(),
    );
    final next = mention.applyTo(
      _windowsDanmakuTextController.text,
      previous: _windowsMention,
    );
    _windowsMention = mention;
    _windowsDanmakuTextController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _windowsDanmakuFocusNode.requestFocus();
  }

  void _focusWindowsDanmaku() => _windowsDanmakuFocusNode.requestFocus();

  void _toggleWindowsEmotePanel() {
    if (kReleaseMode && !liveController.isMainLogin) {
      SmartDialog.showToast('账号未登录');
      return;
    }
    setState(() => _windowsEmotePanelVisible = !_windowsEmotePanelVisible);
  }

  void _insertWindowsEmote(Emoticon emote, double? _, double? _) {
    final emoji = emote.emoji;
    if (emoji == null || emoji.isEmpty) return;
    final value = _windowsDanmakuTextController.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final text = value.text.replaceRange(selection.start, selection.end, emoji);
    _windowsDanmakuTextController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: selection.start + emoji.length,
      ),
    );
    setState(() => _windowsEmotePanelVisible = false);
    _windowsDanmakuFocusNode.requestFocus();
  }

  Future<void> _sendWindowsEmoticon(Emoticon emote) async {
    final emoticonUnique = emote.emoticonUnique;
    if (emoticonUnique == null ||
        emoticonUnique.isEmpty ||
        _windowsDanmakuSending) {
      return;
    }
    setState(() {
      _windowsDanmakuSending = true;
      _windowsEmotePanelVisible = false;
    });
    final res = await LiveHttp.sendLiveMsg(
      roomId: liveController.roomId,
      msg: emoticonUnique,
      dmType: 1,
      emoticonOptions: '[object Object]',
    );
    if (!mounted) return;
    if (res.isSuccess) {
      unawaited(liveController.getUserMedal());
    } else {
      res.toast();
    }
    setState(() => _windowsDanmakuSending = false);
  }

  Widget _buildWindowsEmotePanel() => DecoratedBox(
    decoration: BoxDecoration(
      color: _windowsTokens.chromeSurface,
      border: Border.all(color: _windowsTokens.border.withValues(alpha: 0.82)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.36),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: LiveEmotePanel(
      roomId: liveController.roomId,
      onChoose: _insertWindowsEmote,
      onSendEmoticonUnique: _sendWindowsEmoticon,
    ),
  );

  KeyEventResult _handleWindowsDanmakuKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.enter) {
      _sendWindowsDanmaku();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _sendWindowsDanmaku() async {
    final text = _windowsDanmakuTextController.text;
    final mention = _windowsMention;
    final replyBody = mention?.bodyOf(text);
    final message = (replyBody ?? text).trim();
    if (message.isEmpty || _windowsDanmakuSending) return;
    if (kReleaseMode && !liveController.isMainLogin) {
      SmartDialog.showToast('账号未登录');
      return;
    }

    setState(() => _windowsDanmakuSending = true);
    final res = await LiveHttp.sendLiveMsg(
      roomId: liveController.roomId,
      msg: message,
      replyMid: replyBody != null ? mention!.mid : 0,
      replayDmid: replyBody != null ? mention!.dmid : '',
    );
    if (!mounted) return;
    if (res.isSuccess) {
      _windowsMention = null;
      _windowsDanmakuTextController.clear();
      _windowsDanmakuFocusNode.requestFocus();
      unawaited(liveController.getUserMedal());
    } else {
      res.toast();
    }
    setState(() => _windowsDanmakuSending = false);
  }

  Widget _buildWindowsFansMedalButton() {
    if (!liveController.isMainLogin) return const SizedBox.shrink();
    return Obx(() {
      final medal = liveController.medal.value;
      if (medal == null) {
        return IconButton(
          tooltip: '粉丝勋章',
          onPressed: showMedalDialog,
          color: _windowsTokens.muted,
          icon: const Icon(Icons.workspace_premium_outlined, size: 20),
        );
      }
      return Tooltip(
        message: '粉丝勋章',
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: _windowsTokens.actionRadius,
            onTap: showMedalDialog,
            child: SizedBox(
              height: 40,
              child: Center(
                child: MedalWidget.fromMedalInfo(
                  medal: medal,
                  padding: MedalWidget.mediumPadding,
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildWindowsInlineInput() {
    final tokens = _windowsTokens;
    final darkComposer = switch (tokens.family) {
      WindowsNeoThemeFamily.ark ||
      WindowsNeoThemeFamily.exAstris ||
      WindowsNeoThemeFamily.corporate => true,
      _ => false,
    };
    final composerSurface = darkComposer
        ? tokens.chromeSurface
        : tokens.surfaceRaised;
    final composerInk = darkComposer ? Colors.white : tokens.ink;
    final sendForeground = tokens.accent.computeLuminance() > 0.50
        ? Colors.black
        : Colors.white;
    return Container(
      constraints: const BoxConstraints(minHeight: 62, maxHeight: 126),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: composerSurface,
        border: Border(
          top: BorderSide(
            color: darkComposer
                ? Colors.white.withValues(alpha: 0.16)
                : tokens.border.withValues(alpha: 0.72),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        spacing: 6,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Obx(() {
            final enabled = plPlayerController.enableShowDanmaku.value;
            return IconButton(
              tooltip: enabled ? '关闭弹幕' : '开启弹幕',
              onPressed: () {
                final newValue = !enabled;
                plPlayerController.enableShowDanmaku.value = newValue;
                if (!plPlayerController.tempPlayerConf) {
                  GStorage.setting.put(
                    SettingBoxKey.enableShowLiveDanmaku,
                    newValue,
                  );
                }
              },
              color: enabled ? tokens.accent : tokens.muted,
              icon: Icon(
                enabled ? CustomIcons.dm_on : CustomIcons.dm_off,
                size: 20,
              ),
            );
          }),
          Expanded(
            child: TextField(
              controller: _windowsDanmakuTextController,
              focusNode: _windowsDanmakuFocusNode,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendWindowsDanmaku(),
              style: TextStyle(color: composerInk, fontSize: 14),
              decoration: InputDecoration(
                hintText: '输入弹幕，按 Enter 发送',
                hintStyle: TextStyle(
                  color: darkComposer
                      ? Colors.white.withValues(alpha: 0.50)
                      : tokens.muted,
                ),
                filled: true,
                fillColor: darkComposer
                    ? Colors.white.withValues(alpha: 0.07)
                    : tokens.hover.withValues(alpha: 0.62),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: tokens.actionRadius,
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: tokens.actionRadius,
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: tokens.actionRadius,
                  borderSide: BorderSide(
                    color: tokens.accent.withValues(alpha: 0.85),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '表情',
            onPressed: _toggleWindowsEmotePanel,
            color: _windowsEmotePanelVisible ? tokens.accent : tokens.muted,
            icon: Icon(
              _windowsEmotePanelVisible
                  ? Icons.emoji_emotions
                  : Icons.emoji_emotions_outlined,
              size: 20,
            ),
          ),
          _buildWindowsFansMedalButton(),
          Builder(
            builder: (context) => Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: tokens.actionRadius,
                onTapDown: liveController.onLikeTapDown,
                onTapUp: liveController.onLikeTapUp,
                onTapCancel: liveController.onLikeTapUp,
                child: Tooltip(
                  message: '点赞',
                  child: SizedBox.square(
                    dimension: 40,
                    child: Icon(
                      Icons.thumb_up_off_alt,
                      size: 20,
                      color: tokens.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _windowsDanmakuTextController,
            builder: (context, value, _) {
              final canSend =
                  value.text.trim().isNotEmpty && !_windowsDanmakuSending;
              return IconButton.filled(
                tooltip: '发送',
                onPressed: canSend ? _sendWindowsDanmaku : null,
                style: IconButton.styleFrom(
                  backgroundColor: tokens.accent,
                  foregroundColor: sendForeground,
                  disabledBackgroundColor: tokens.hover,
                  disabledForegroundColor: tokens.muted,
                ),
                icon: _windowsDanmakuSending
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget get _buildInputWidget {
    final child = Container(
      padding: .only(top: 5, left: 10, right: 10, bottom: padding.bottom),
      height: 70 + padding.bottom,
      decoration: const BoxDecoration(
        borderRadius: .vertical(top: .circular(20)),
        border: Border(top: BorderSide(color: Color(0x1AFFFFFF))),
        color: Color(0x1AFFFFFF),
      ),
      child: GestureDetector(
        onTap: liveController.onSendDanmaku,
        behavior: .opaque,
        child: Padding(
          padding: const .only(top: 5, bottom: 10),
          child: Align(
            alignment: .topCenter,
            child: Row(
              spacing: 6,
              children: [
                Obx(
                  () {
                    final enableShowLiveDanmaku =
                        plPlayerController.enableShowLiveDanmaku.value;
                    return SizedBox(
                      width: 34,
                      height: 34,
                      child: IconButton(
                        style: IconButton.styleFrom(padding: .zero),
                        onPressed: liveController.toggleDanmaku,
                        icon: enableShowLiveDanmaku
                            ? const Icon(
                                size: 22,
                                CustomIcons.dm_on,
                                color: baseWhite,
                              )
                            : const Icon(
                                size: 22,
                                CustomIcons.dm_off,
                                color: baseWhite,
                              ),
                      ),
                    );
                  },
                ),
                ?medalBtn,
                const Expanded(
                  child: Text('发送弹幕', style: TextStyle(color: baseWhite)),
                ),
                Builder(
                  builder: (context) {
                    final isLogin = kDebugMode || liveController.isMainLogin;
                    final colorScheme = ColorScheme.of(context);
                    return Material(
                      type: MaterialType.transparency,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          InkWell(
                            overlayColor: _overlayColor(colorScheme),
                            customBorder: const CircleBorder(),
                            onTap: isLogin
                                ? null
                                : liveController.toastNotLogin,
                            onTapDown: isLogin
                                ? liveController.onLikeTapDown
                                : null,
                            onTapUp: isLogin
                                ? liveController.onLikeTapUp
                                : null,
                            onTapCancel: isLogin
                                ? liveController.onLikeTapUp
                                : null,
                            child: const SizedBox.square(
                              dimension: 34,
                              child: Icon(
                                size: 22,
                                color: baseWhite,
                                Icons.thumb_up_off_alt,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 30,
                            top: -12,
                            child: Obx(() {
                              final likeClickTime =
                                  liveController.likeClickTime.value;
                              if (likeClickTime == 0) {
                                return const SizedBox.shrink();
                              }
                              return AnimatedSwitcher(
                                duration: const Duration(milliseconds: 160),
                                transitionBuilder: (child, animation) {
                                  return ScaleTransition(
                                    scale: animation,
                                    child: child,
                                  );
                                },
                                child: Text(
                                  key: ValueKey(likeClickTime),
                                  'x$likeClickTime',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: colorScheme.isDark
                                        ? colorScheme.primary
                                        : colorScheme.inversePrimary,
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                SizedBox(
                  width: 34,
                  height: 34,
                  child: IconButton(
                    style: IconButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => liveController.onSendDanmaku(true),
                    icon: const Icon(
                      size: 22,
                      color: baseWhite,
                      Icons.emoji_emotions_outlined,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (liveController.showSuperChat) {
      return Stack(
        children: [
          child,
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            child: Obx(
              () => _BorderIndicator(
                radius: const Radius.circular(20),
                isLeft: liveController.pageIndex.value == 0,
              ),
            ),
          ),
        ],
      );
    }
    return child;
  }

  WidgetStateProperty<Color?>? _overlayColor(ColorScheme colorScheme) =>
      WidgetStateProperty.resolveWith((Set<WidgetState> states) {
        final color = states.contains(WidgetState.selected)
            ? colorScheme.primary
            : colorScheme.onSurfaceVariant;
        if (states.contains(WidgetState.pressed)) {
          return color.withValues(alpha: 0.1);
        } else if (states.contains(WidgetState.hovered)) {
          return color.withValues(alpha: 0.08);
        } else if (states.contains(WidgetState.focused)) {
          return color.withValues(alpha: 0.1);
        } else {
          return Colors.transparent;
        }
      });
}

class _BorderIndicator extends LeafRenderObjectWidget {
  const _BorderIndicator({
    required this.radius,
    required this.isLeft,
  });

  final Radius radius;
  final bool isLeft;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderBorderIndicator(
      radius: radius,
      isLeft: isLeft,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBorderIndicator renderObject,
  ) {
    renderObject
      ..radius = radius
      ..isLeft = isLeft;
  }
}

class _RenderBorderIndicator extends RenderBox {
  _RenderBorderIndicator({
    required this._radius,
    required this._isLeft,
  });

  Radius _radius;
  Radius get radius => _radius;
  set radius(Radius value) {
    if (_radius == value) return;
    _radius = value;
    markNeedsLayout();
  }

  bool _isLeft;
  bool get isLeft => _isLeft;
  set isLeft(bool value) {
    if (_isLeft == value) return;
    _isLeft = value;
    markNeedsPaint();
  }

  @override
  void performLayout() {
    size = constraints.constrainDimensions(constraints.maxWidth, _radius.x);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final size = this.size;
    final canvas = context.canvas;
    final width = size.width / 2;

    BoxBorder.paintNonUniformBorder(
      canvas,
      Rect.fromLTWH(
        offset.dx + (_isLeft ? 0 : width),
        offset.dy,
        width,
        size.height,
      ),
      borderRadius: BorderRadius.only(
        topLeft: _isLeft ? _radius : .zero,
        topRight: _isLeft ? .zero : _radius,
      ),
      textDirection: null,
      top: const BorderSide(),
      color: Colors.white38,
    );
  }
}

class LiveDanmaku extends StatefulWidget {
  final LiveRoomController liveRoomController;
  final PlPlayerController plPlayerController;
  final bool isPipMode;
  final bool isFullScreen;
  final Size size;

  const LiveDanmaku({
    super.key,
    required this.liveRoomController,
    required this.plPlayerController,
    this.isPipMode = false,
    required this.isFullScreen,
    required this.size,
  });

  @override
  State<LiveDanmaku> createState() => _LiveDanmakuState();

  bool get notFullscreen => !isFullScreen || isPipMode;
}

class _LiveDanmakuState extends State<LiveDanmaku> {
  PlPlayerController get plPlayerController => widget.plPlayerController;

  @override
  void didUpdateWidget(LiveDanmaku oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notFullscreen != widget.notFullscreen &&
        !DanmakuOptions.sameFontScale) {
      plPlayerController.danmakuController?.updateOption(
        DanmakuOptions.get(notFullscreen: widget.notFullscreen),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final option = DanmakuOptions.get(notFullscreen: widget.notFullscreen);
    return Obx(
      () => AnimatedOpacity(
        opacity: plPlayerController.enableShowLiveDanmaku.value
            ? plPlayerController.danmakuOpacity.value
            : 0,
        duration: const Duration(milliseconds: 100),
        child: DanmakuScreen<DanmakuExtra>(
          createdController: (e) {
            widget.liveRoomController.danmakuController =
                plPlayerController.danmakuController = e;
          },
          option: option,
          size: widget.size,
        ),
      ),
    );
  }
}
