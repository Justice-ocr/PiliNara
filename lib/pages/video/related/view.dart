import 'package:PiliPlus/pages/video/controller.dart';
import 'package:PiliPlus/services/windows_video_tab_service.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_horizontal_video_tile.dart';
import 'dart:math';

import 'package:PiliPlus/common/skeleton/video_card_h.dart';
import 'package:PiliPlus/common/sliver_single_child_delegate.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/video_card/video_card_h.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/model_hot_video_item.dart';
import 'package:PiliPlus/pages/video/related/controller.dart';
import 'package:PiliPlus/utils/extension/get_ext.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

const _kBaseMainAxisExtent = 110.0;
const _kCardVerticalPadding = 10.0;
const _kMinTitleMetadataGap = 6.0;
const _kCoverTextGap = 10.0;
const _kBaseMinCardWidth = 300.0;
const _kBaseMinTextWidth =
    _kBaseMinCardWidth -
    Style.safeSpace * 2 -
    (_kBaseMainAxisExtent - _kCardVerticalPadding) * Style.aspectRatio -
    _kCoverTextGap;

@visibleForTesting
double measureRelatedVideoMainAxisExtent(BuildContext context) {
  final textScaler = MediaQuery.textScalerOf(context);
  final textDirection = Directionality.of(context);
  final locale = Localizations.maybeLocaleOf(context);
  final defaultTextStyle = DefaultTextStyle.of(context);
  final defaultStyle = defaultTextStyle.style;
  final textHeightBehavior =
      defaultTextStyle.textHeightBehavior ??
      DefaultTextHeightBehavior.maybeOf(context);
  final titleFontSize = Theme.of(context).textTheme.bodyMedium!.fontSize!;
  final boldText = MediaQuery.boldTextOf(context);
  final lineHeightOverride = MediaQuery.maybeLineHeightScaleFactorOverrideOf(
    context,
  );
  final letterSpacingOverride = MediaQuery.maybeLetterSpacingOverrideOf(
    context,
  );
  final wordSpacingOverride = MediaQuery.maybeWordSpacingOverrideOf(context);

  double measureHeight(String text, TextStyle style, int maxLines) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
      locale: locale,
      maxLines: maxLines,
      textHeightBehavior: textHeightBehavior,
    )..layout();
    final height = painter.height;
    painter.dispose();
    return height;
  }

  final titleStyle = defaultStyle.merge(
    TextStyle(
      fontSize: titleFontSize,
      height: lineHeightOverride ?? 1.42,
      letterSpacing: letterSpacingOverride ?? 0.3,
      wordSpacing: wordSpacingOverride,
      fontWeight: boldText ? FontWeight.bold : null,
    ),
  );
  final metaStyle = defaultStyle.copyWith(
    fontSize: 12,
    height: lineHeightOverride,
    fontWeight: boldText ? FontWeight.bold : null,
    letterSpacing: letterSpacingOverride,
    wordSpacing: wordSpacingOverride,
  );

  final titleHeight = measureHeight('国Ag\n国Ag', titleStyle, 2);
  final ownerHeight = measureHeight(
    '国Ag',
    metaStyle.copyWith(height: lineHeightOverride ?? 1),
    1,
  );
  final statHeight = max(13.0, measureHeight('1.2万Ag', metaStyle, 1));
  final contentHeight =
      titleHeight + _kMinTitleMetadataGap + ownerHeight + 3 + statHeight;

  return max(
    _kBaseMainAxisExtent,
    (contentHeight + _kCardVerticalPadding).ceilToDouble(),
  );
}

@visibleForTesting
int calcRelatedVideoColumns({
  required double width,
  required double smallCardWidth,
  required double textScale,
  required double mainAxisExtent,
}) {
  final coverWidth =
      (mainAxisExtent - _kCardVerticalPadding) * Style.aspectRatio;
  final minCardWidth = max(
    _kBaseMinCardWidth * textScale,
    coverWidth +
        Style.safeSpace * 2 +
        _kCoverTextGap +
        _kBaseMinTextWidth * textScale,
  );
  return max(
    1,
    min(
      (width / (smallCardWidth * 2)).ceil(),
      (width / minCardWidth).floor(),
    ),
  );
}

class RelatedVideoPanel extends StatefulWidget {
  const RelatedVideoPanel({super.key, required this.heroTag});
  final String heroTag;
  @override
  State<RelatedVideoPanel> createState() => _RelatedVideoPanelState();
}

class _RelatedVideoPanelState extends State<RelatedVideoPanel> {
  late final RelatedController _relatedController;

  @override
  void initState() {
    super.initState();
    _relatedController = Get.putOrFind(
      () => RelatedController(
        bvid: Get.find<VideoDetailController>(tag: widget.heroTag).bvid,
      ),
      tag: widget.heroTag,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (WindowsVideoTabService.enabled) {
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
        sliver: Obx(
          () => _buildWindowsBody(_relatedController.loadingState.value),
        ),
      );
    }
    final textScaler = MediaQuery.textScalerOf(context);
    final titleSize = Theme.of(context).textTheme.bodyMedium!.fontSize!;
    final textScale = max(
      1.0,
      max(textScaler.scale(12) / 12, textScaler.scale(titleSize) / titleSize),
    );
    final mainAxisExtent = measureRelatedVideoMainAxisExtent(context);
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        // 保留列宽偏好，但每列至少 300dp；默认字号下 600dp 才进入双栏。
        final columns = calcRelatedVideoColumns(
          width: width,
          smallCardWidth: Grid.smallCardWidth,
          textScale: textScale,
          mainAxisExtent: mainAxisExtent,
        );
        final gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisExtent: mainAxisExtent,
          mainAxisSpacing: 2,
        );
        return SliverPadding(
          padding: const EdgeInsets.only(top: 7, bottom: 100),
          sliver: Obx(() => _buildBody(
            _relatedController.loadingState.value,
            gridDelegate,
          )),
        );
      },
    );
  }

  Widget _buildWindowsBody(
    LoadingState<List<HotVideoItemModel>?> loadingState,
  ) {
    const delegate = SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 1,
      mainAxisExtent: 132,
      mainAxisSpacing: 10,
    );
    return switch (loadingState) {
      Loading() => SliverGrid.builder(
        gridDelegate: delegate,
        itemCount: 6,
        itemBuilder: (_, _) => const WindowsNeoHorizontalTileSkeleton(),
      ),
      Success(:final response) =>
        response != null && response.isNotEmpty
            ? SliverGrid.builder(
                gridDelegate: delegate,
                itemCount: response.length,
                itemBuilder: (context, index) => WindowsNeoHorizontalVideoTile(
                  videoItem: response[index],
                  onRemove: () => _relatedController.loadingState
                    ..value.data!.removeAt(index)
                    ..refresh(),
                ),
              )
            : const SliverToBoxAdapter(),
      Error(:final errMsg) => HttpError(
        errMsg: errMsg,
        onReload: _relatedController.onReload,
      ),
    };
  }

  Widget _buildBody(
    LoadingState<List<HotVideoItemModel>?> loadingState,
    SliverGridDelegate gridDelegate,
  ) {
    return switch (loadingState) {
      Loading() => SliverGrid(
        gridDelegate: gridDelegate,
        delegate: const SliverSingleChildDelegate(
          count: 10,
          child: VideoCardHSkeleton(),
        ),
      ),
      Success(:final response) =>
        response != null && response.isNotEmpty
            ? SliverGrid.builder(
                gridDelegate: gridDelegate,
                itemBuilder: (context, index) {
                  return VideoCardH(
                    videoItem: response[index],
                    adaptive: true,
                    onRemove: () => _relatedController.loadingState
                      ..value.data!.removeAt(index)
                      ..refresh(),
                  );
                },
                itemCount: response.length,
              )
            : const SliverToBoxAdapter(),
      Error(:final errMsg) => HttpError(
        errMsg: errMsg,
        onReload: _relatedController.onReload,
      ),
    };
  }
}
