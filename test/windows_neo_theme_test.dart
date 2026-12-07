import 'package:PiliPlus/pages/search_result/view.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_media_meta.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_page.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_rhythm_rail.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_section_tabs.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_state.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_stage.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_theme_studio.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_video_search_tile.dart';
import 'package:PiliPlus/windows_ui/foundation/windows_neo_theme.dart';
import 'package:PiliPlus/windows_ui/shell/windows_neo_shell.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('theme registry defines every selectable Windows theme', () {
    final families = WindowsNeoThemeRegistry.values
        .map((definition) => definition.family)
        .toList();

    expect(families, orderedEquals(WindowsNeoThemeFamily.values));
    for (final definition in WindowsNeoThemeRegistry.values) {
      final tokens = definition.buildTokens(
        ThemeData.light(),
        definition.defaultDepth,
      );
      expect(tokens.definition, same(definition));
      expect(definition.label, isNotEmpty);
      expect(definition.description, isNotEmpty);
      if (definition.family != WindowsNeoThemeFamily.miku) {
        expect(definition.defaultDepth, WindowsNeoThemeDepth.maximal);
      }
    }
  });

  test('theme family and depth remain independent axes', () {
    final theme = ThemeData.light();
    final maximalArk = WindowsNeoTokens.fromTheme(
      theme,
      family: WindowsNeoThemeFamily.ark,
      depth: WindowsNeoThemeDepth.maximal,
    );
    final compactArk = WindowsNeoTokens.fromTheme(
      theme,
      family: WindowsNeoThemeFamily.ark,
      depth: WindowsNeoThemeDepth.moderate,
    );

    expect(maximalArk.family, WindowsNeoThemeFamily.ark);
    expect(maximalArk.depth, WindowsNeoThemeDepth.maximal);
    expect(compactArk.family, WindowsNeoThemeFamily.ark);
    expect(compactArk.depth, WindowsNeoThemeDepth.moderate);
    expect(maximalArk.accent, const Color(0xFF18D1FF));
    expect(compactArk.accent, maximalArk.accent);
  });

  test('WindowsNeoTheme installs light workspace tokens', () {
    final theme = WindowsNeoTheme.apply(
      ThemeData(
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      ),
    );
    final tokens = theme.extension<WindowsNeoTokens>();

    expect(tokens, isNotNull);
    expect(tokens!.background, isNot(tokens.surface));
    expect(tokens.sidebar, const Color(0xFFD0E7E5));
    expect(tokens.accent, const Color(0xFF39C5BB));
    expect(WindowsNeoTokens.iceCyan, const Color(0xFF70D8E6));
    expect(WindowsNeoTokens.sakuraPink, const Color(0xFFFFA2BD));
    expect(tokens.workspaceTabGradient.colors, hasLength(2));
    expect(tokens.cardAccentGradient.colors, hasLength(3));
    final selectionColors = tokens.sidebarSelectionGradient.colors;
    expect(selectionColors, hasLength(3));
    expect(
      selectionColors.last.computeLuminance(),
      greaterThan(selectionColors.first.computeLuminance()),
    );
    expect(
      tokens.sidebar.computeLuminance(),
      lessThan(tokens.background.computeLuminance()),
    );
    expect(
      tokens.background.computeLuminance(),
      lessThan(tokens.surface.computeLuminance()),
    );
    expect(tokens.pagePadding, 24);
    expect(tokens.sectionTabHeight, 40);
    expect(tokens.gridGap, 16);
    expect(tokens.radiusMd, 10);
    expect(tokens.motionFast, const Duration(milliseconds: 140));
    expect(tokens.motionStandard, const Duration(milliseconds: 200));
    expect(tokens.motionPage, const Duration(milliseconds: 240));
    expect(tokens.motionLoading, const Duration(milliseconds: 1100));
    expect(
      theme.pageTransitionsTheme.builders[TargetPlatform.windows],
      isA<WindowsNeoPageTransitionsBuilder>(),
    );
    expect(theme.dialogTheme.backgroundColor, tokens.surface);
    expect(theme.dialogTheme.surfaceTintColor, Colors.transparent);
    expect(theme.bottomSheetTheme.modalBackgroundColor, tokens.surface);
    expect(theme.bottomSheetTheme.surfaceTintColor, Colors.transparent);
    expect(theme.visualDensity, VisualDensity.compact);
  });

  test('WindowsNeoTheme installs dark workspace tokens', () {
    final theme = WindowsNeoTheme.apply(
      ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
      ),
    );
    final tokens = theme.extension<WindowsNeoTokens>();

    expect(tokens, isNotNull);
    expect(tokens!.background, const Color(0xFF11191D));
    expect(tokens.surface, const Color(0xFF202A2F));
    expect(tokens.sidebar, const Color(0xFF172327));
    expect(tokens.background.computeLuminance(), lessThan(0.02));
    expect(WindowsNeoShell, isA<Type>());
    expect(WindowsNeoPage, isA<Type>());
    expect(WindowsNeoVideoSearchTile, isA<Type>());
    expect(SearchResultPage, isA<Type>());
  });

  test('Endfield theme uses rectangular yellow engineering tokens', () {
    final theme = WindowsNeoTheme.apply(
      ThemeData.light(),
      family: WindowsNeoThemeFamily.endfield,
    );
    final tokens = theme.extension<WindowsNeoTokens>();
    final darkTokens = WindowsNeoTokens.fromTheme(
      ThemeData.dark(),
      family: WindowsNeoThemeFamily.endfield,
    );

    expect(tokens, isNotNull);
    expect(tokens!.family, WindowsNeoThemeFamily.endfield);
    expect(tokens.accent, const Color(0xFFFFFA00));
    expect(tokens.ink, const Color(0xFF191919));
    expect(tokens.background, const Color(0xFFE9E9E2));
    expect(tokens.radiusSm, 0);
    expect(tokens.radiusMd, 0);
    expect(tokens.radiusLg, 0);
    expect(
      tokens.identity.backdropPattern,
      WindowsNeoBackdropPattern.engineeringGrid,
    );
    expect(tokens.identity.usesSquaredGeometry, isTrue);
    expect(darkTokens.background, const Color(0xFF141414));
    expect(darkTokens.ink, const Color(0xFFF4F4EE));
  });

  test('theme families keep their intended geometry contracts', () {
    final theme = ThemeData.light();
    final ark = WindowsNeoTokens.fromTheme(
      theme,
      family: WindowsNeoThemeFamily.ark,
    );
    final exAstris = WindowsNeoTokens.fromTheme(
      theme,
      family: WindowsNeoThemeFamily.exAstris,
    );
    final popucom = WindowsNeoTokens.fromTheme(
      theme,
      family: WindowsNeoThemeFamily.popucom,
    );
    final corporate = WindowsNeoTokens.fromTheme(
      theme,
      family: WindowsNeoThemeFamily.corporate,
    );

    expect(ark.cardRadius, BorderRadius.zero);
    expect(ark.panelRadius, BorderRadius.zero);
    expect(ark.workspaceTabRadius, BorderRadius.zero);
    expect(ark.chromeSurface, const Color(0xFF080A0B));
    expect(ark.navigationSurface, ark.chromeSurface);
    expect(ark.stageMotifColor, ark.accent);
    expect(ark.structuralSecondaryAccent, ark.accent);
    expect(exAstris.cardRadius, BorderRadius.zero);
    expect(exAstris.panelRadius, BorderRadius.zero);
    expect(exAstris.mediaBadgeRadius, BorderRadius.zero);
    expect(corporate.cardRadius, BorderRadius.zero);
    expect(corporate.panelRadius, BorderRadius.zero);
    expect(corporate.chromeSurface, const Color(0xFF050505));
    expect(popucom.cardRadius, BorderRadius.zero);
    expect(popucom.workspaceTabRadius, BorderRadius.zero);
    expect(popucom.chromeSurface, const Color(0xFF252B35));
    expect(ark.displayFontFallback, contains('Arial Narrow'));
    expect(exAstris.displayFontFallback, contains('Noto Serif SC'));
  });

  test('built-in industrial families keep squared geometry', () {
    final theme = ThemeData.light();
    for (final family in WindowsNeoThemeFamily.values.where(
      (family) =>
          family != WindowsNeoThemeFamily.miku &&
          family != WindowsNeoThemeFamily.custom &&
          family != WindowsNeoThemeFamily.shu,
    )) {
      final tokens = WindowsNeoTokens.fromTheme(theme, family: family);
      expect(tokens.radiusSm, 0, reason: family.name);
      expect(tokens.radiusMd, 0, reason: family.name);
      expect(tokens.radiusLg, 0, reason: family.name);
      expect(tokens.cardRadius, BorderRadius.zero, reason: family.name);
      expect(tokens.chipRadius, BorderRadius.zero, reason: family.name);
      expect(tokens.panelRadius, BorderRadius.zero, reason: family.name);
      expect(
        tokens.workspaceTabRadius,
        BorderRadius.zero,
        reason: family.name,
      );
      expect(
        tokens.sidebarArtworkRadius,
        BorderRadius.zero,
        reason: family.name,
      );
      expect(
        tokens.navigationItemRadius,
        BorderRadius.zero,
        reason: family.name,
      );
      expect(tokens.mediaBadgeRadius, BorderRadius.zero, reason: family.name);
      expect(tokens.actionRadius, BorderRadius.zero, reason: family.name);
    }
  });

  test('Custom family toggles rounded/squared geometry and calibrates accentInk', () {
    final light = ThemeData.light();
    final previousSquared = WindowsNeoThemeController.customSquared.value;
    final previousAccent = WindowsNeoThemeController.customAccent.value;
    addTearDown(() {
      WindowsNeoThemeController.customSquared.value = previousSquared;
      WindowsNeoThemeController.customAccent.value = previousAccent;
    });

    WindowsNeoThemeController.customAccent.value = const Color(0xFFFFFA00);
    WindowsNeoThemeController.customSquared.value = false;
    final rounded = WindowsNeoTokens.fromTheme(
      light,
      family: WindowsNeoThemeFamily.custom,
    );
    expect(rounded.usesRoundedGeometry, isTrue);
    expect(rounded.radiusMd, 10);
    expect(rounded.accentInk.computeLuminance(), lessThan(0.28));

    WindowsNeoThemeController.customSquared.value = true;
    final squared = WindowsNeoTokens.fromTheme(
      light,
      family: WindowsNeoThemeFamily.custom,
    );
    expect(squared.usesRoundedGeometry, isFalse);
    expect(squared.cardRadius, BorderRadius.zero);
    expect(squared.actionRadius, BorderRadius.zero);
  });

  test('Shu family uses celadon-gold palette, soft geometry, and dawn/dusk art', () {
    final lightTokens = WindowsNeoTokens.fromTheme(
      ThemeData.light(),
      family: WindowsNeoThemeFamily.shu,
    );
    final darkTokens = WindowsNeoTokens.fromTheme(
      ThemeData.dark(),
      family: WindowsNeoThemeFamily.shu,
    );

    expect(lightTokens.usesRoundedGeometry, isTrue);
    expect(lightTokens.radiusMd, 12);
    expect(lightTokens.shellMark, '黍');
    expect(lightTokens.shellWordmark, 'SHU');
    expect(lightTokens.accentInk.computeLuminance(), lessThan(0.22));
    expect(darkTokens.isDarkSurface, isTrue);
    expect(
      WindowsNeoThemeFamily.shu.backdropAssetFor(Brightness.light),
      'assets/images/windows_neo_shu_dawn.jpg',
    );
    expect(
      WindowsNeoThemeFamily.shu.backdropAssetFor(Brightness.dark),
      'assets/images/windows_neo_shu_dusk.jpg',
    );
  });

  test('Miku visual identity is isolated from every other family', () {
    for (final definition in WindowsNeoThemeRegistry.values) {
      if (definition.family == WindowsNeoThemeFamily.miku) {
        expect(
          definition.identity.sidebarArtwork,
          WindowsNeoSidebarArtwork.portrait,
        );
        expect(definition.identity.shellMark, '39');
        continue;
      }
      expect(
        definition.identity.sidebarArtwork,
        isNot(WindowsNeoSidebarArtwork.portrait),
        reason: definition.family.name,
      );
      expect(
        definition.identity.shellMark,
        isNot('39'),
        reason: definition.family.name,
      );
      expect(
        definition.identity.shellWordmark,
        isNot('MIKU'),
        reason: definition.family.name,
      );
    }
  });

  testWidgets('stage modes render across every theme family', (tester) async {
    for (final family in WindowsNeoThemeFamily.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: WindowsNeoTheme.apply(ThemeData.light(), family: family),
          home: const Scaffold(
            body: SizedBox(
              width: 1200,
              height: 720,
              child: Column(
                children: [
                  Expanded(
                    child: WindowsNeoStageFrame(
                      mode: WindowsNeoStageMode.browse,
                      stateLabel: 'HOME',
                      stateIndex: 1,
                      child: const SizedBox.expand(),
                    ),
                  ),
                  const SizedBox(
                    height: 220,
                    child: WindowsNeoMediaStage(
                      mode: WindowsNeoStageMode.video,
                      stateLabel: 'DETAILS',
                      child: ColoredBox(color: Colors.black),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: family.name);
    }
  });

  testWidgets('scene compositions render across every family', (tester) async {
    for (final family in WindowsNeoThemeFamily.values) {
      for (final scene in WindowsNeoStageScene.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: WindowsNeoTheme.apply(ThemeData.light(), family: family),
            home: Scaffold(
              body: SizedBox(
                width: 1200,
                height: 720,
                child: scene.mode == WindowsNeoStageMode.browse
                    ? WindowsNeoStageFrame(
                        mode: scene.mode,
                        scene: scene,
                        stateLabel: scene.label,
                        stateIndex: scene.index,
                        child: const SizedBox.expand(),
                      )
                    : WindowsNeoMediaStage(
                        mode: scene.mode,
                        scene: scene,
                        stateLabel: scene.label,
                        stateIndex: scene.index,
                        child: const ColoredBox(color: Colors.black),
                      ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: '${family.name}/${scene.name}',
        );
      }
    }
  });

  testWidgets('shared rhythm markers render without layout exceptions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WindowsNeoTheme.apply(ThemeData.light()),
        home: Scaffold(
          body: Column(
            children: [
              const WindowsNeoRhythmRail(),
              const WindowsNeoHeaderBeat(),
              const WindowsNeoHeaderWave(),
              const WindowsNeoActiveBeat(active: true),
              const WindowsNeoSectionHeader(child: Text('Search history')),
              SizedBox(
                width: 280,
                child: DefaultTabController(
                  length: 2,
                  child: Builder(
                    builder: (context) => WindowsNeoSectionTabs(
                      controller: DefaultTabController.of(context),
                      tabs: const [
                        Tab(text: '推荐'),
                        Tab(text: '热门'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('windows-neo-header-beat')), findsOneWidget);
    expect(find.byType(WindowsNeoRhythmRail), findsNWidgets(3));
    expect(find.byKey(const Key('windows-neo-header-wave')), findsOneWidget);
    expect(find.byType(WindowsNeoActiveBeat), findsOneWidget);
    expect(find.byType(WindowsNeoSectionHeader), findsOneWidget);
    expect(find.byType(WindowsNeoSectionTabs), findsOneWidget);
    expect(find.byType(TabBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('field terminal replaces the Miku empty-state mark', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WindowsNeoTheme.apply(
          ThemeData.light(),
          family: WindowsNeoThemeFamily.endfield,
        ),
        home: const Scaffold(
          body: CustomScrollView(
            slivers: [
              WindowsNeoSliverState(
                icon: Icons.inbox_outlined,
                title: 'No items',
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('01'), findsOneWidget);
    expect(find.text('39'), findsNothing);
  });

  test('dual-track accentInk ensures readable light-mode contrast', () {
    for (final family in WindowsNeoThemeFamily.values) {
      final lightTokens = WindowsNeoTokens.fromTheme(
        ThemeData.light(),
        family: family,
      );
      expect(
        lightTokens.accentInk.computeLuminance(),
        lessThan(0.32),
        reason: '${family.name} light accentInk should remain readable',
      );
      expect(
        lightTokens.displayFontFallback,
        isNotEmpty,
        reason: family.name,
      );
    }
  });

  testWidgets('WindowsNeoThemeStudio and WindowsNeoTag render cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WindowsNeoTheme.apply(ThemeData.light()),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                WindowsNeoThemeStudio(),
                WindowsNeoTag(text: '已关注'),
                WindowsNeoTag(text: '充电专属', tone: WindowsNeoTagTone.danger),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Windows Neo 主题工作室'), findsOneWidget);
    expect(find.text('已关注'), findsOneWidget);
    expect(find.text('充电专属'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
