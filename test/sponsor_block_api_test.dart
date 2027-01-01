import 'dart:convert';
import 'dart:io';

import 'package:PiliPlus/common/widgets/pair.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/sponsor_block.dart';
import 'package:PiliPlus/models/common/sponsor_block/action_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/post_segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/sponsor_block_server_store.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const oldHost =
      'bili-community-segments-pilot-20261205.young-heart-7bbd.workers.dev';
  const server = 'https://bsb.prts.cc';
  const userId = '0123456789abcdef0123456789abcdef';
  late Directory temp;
  final calls = <RequestOptions>[];
  final mock = InterceptorsWrapper(
    onRequest: (request, handler) {
      calls.add(request);
      final path = request.uri.path;
      final Object data = switch (path) {
        '/api/skipSegments' => [
          {
            'category': 'sponsor',
            'actionType': 'skip',
            'segment': [1.125, 2],
            'videoDuration': 30,
            'UUID': 'seg',
          },
        ],
        '/api/userInfo' => {
          'viewCount': 5,
          'minutesSaved': 1.5,
          'segmentCount': 2,
        },
        '/api/portVideo' =>
          request.method == 'GET' ? {'ytbID': 'yt'} : {'UUID': 'binding'},
        '/api/status/uptime' => 123,
        _ => '',
      };
      handler.resolve(
        Response<dynamic>(
          requestOptions: request,
          statusCode: path == '/api/ready' ? 404 : 200,
          data: data,
        ),
      );
    },
  );

  setUpAll(() async {
    temp = await Directory('.dart_tool').createTemp('sponsor-block-');
    Hive.init(temp.path);
    GStorage.setting = await Hive.openBox('setting');
    GStorage.localCache = await Hive.openBox('localCache');
    Request();
    Request.dio.interceptors.insert(0, mock);
  });
  tearDownAll(() async {
    Request.dio.interceptors.remove(mock);
    await Hive.close();
    await temp.delete(recursive: true);
  });
  setUp(() async {
    calls.clear();
    await GStorage.setting.clear();
    await GStorage.setting.put(SettingBoxKey.blockUserID, userId);
  });
  tearDown(() {
    for (final request in calls) {
      expect(request.extra['account'], isA<NoAccount>());
      expect(request.headers.containsKey('cookie'), isFalse);
      expect(request.uri.host, isNot(oldHost));
    }
  });

  test('a new upstream identity persists across server changes', () async {
    await GStorage.setting.delete(SettingBoxKey.blockUserID);
    final id = Pref.blockUserID;
    expect(id, matches(RegExp(r'^[a-f0-9]{32}$')));
    await GStorage.setting.put(SettingBoxKey.blockServer, 'https://example.org');
    expect(Pref.blockUserID, id);
    expect(GStorage.setting.get(SettingBoxKey.blockUserID), id);
  });

  test('retired Neo host is rejected before sending an identity', () async {
    for (final url in [
      'https://$oldHost/community',
      'https://$oldHost',
      '${oldHost.toUpperCase()}.:443/community/',
      'http://$oldHost:8080/other',
    ]) {
      expect(SponsorBlockServerStore.normalizeUrl(url), isNull);
      await GStorage.setting.put(SettingBoxKey.blockServer, url);
      await SponsorBlock.voteOnSponsorTime(uuid: 'seg', type: 1);
      expect(calls.last.uri.origin, server);
      expect(calls.last.queryParameters['userID'], userId);
      expect(GStorage.setting.containsKey(SettingBoxKey.blockServer), isFalse);
    }
  });

  test('preserves custom hosts and base paths including community', () async {
    for (final url in [
      'https://custom.workers.dev/community',
      'http://localhost:8080/custom',
      'https://$oldHost.example.org',
    ]) {
      await GStorage.setting.put(SettingBoxKey.blockServer, url);
      await SponsorBlock.viewedVideoSponsorTime('seg');
      expect(calls.last.uri.toString(), '$url/api/viewedVideoSponsorTime');
      expect(calls.last.data, {'UUID': 'seg'});
      expect(GStorage.setting.get(SettingBoxKey.blockServer), url);
    }
  });

  test('queries upstream and converts seconds to milliseconds', () async {
    final result = await SponsorBlock.getSkipSegments(bvid: 'BV1', cid: 7);
    final request = calls.single;
    expect(request.method, 'GET');
    expect(request.uri.origin, server);
    expect(request.uri.path, '/api/skipSegments');
    expect(request.queryParameters, {'videoID': 'BV1', 'cid': 7});
    expect(result.data.single.segment, [1125, 2000]);
    expect(result.data.single.videoDuration, 30000);
  });

  test('submits AIGC subcategories and votes with the saved userID', () async {
    final result = await SponsorBlock.postSkipSegments(
      bvid: 'BV1',
      cid: 7,
      videoDuration: 30,
      segments: [
        PostSegmentModel(
          segment: Pair(first: 0, second: 0),
          category: SegmentType.aigc,
          subCategory: SegmentSubCategory.aigc_script,
          actionType: ActionType.full,
        ),
      ],
    );
    expect(result.data.single.uuid, 'seg');
    final post = calls.single;
    expect(post.method, 'POST');
    expect(post.uri.path, '/api/skipSegments');
    expect(post.data['userID'], userId);
    expect(post.data['cid'], '7');
    expect(post.data['segments'], [
      {
        'segment': [0, 0],
        'category': 'aigc_script',
        'actionType': 'full',
      },
    ]);
    await SponsorBlock.voteOnSponsorTime(uuid: 'seg', category: 'intro');
    expect(calls.last.method, 'POST');
    expect(calls.last.uri.path, '/api/voteOnSponsorTime');
    expect(calls.last.queryParameters, {
      'UUID': 'seg',
      'category': 'intro',
      'userID': userId,
    });
  });

  test('reads contribution statistics and falls back to uptime', () async {
    const fields = ['viewCount', 'minutesSaved', 'segmentCount'];
    final info = (await SponsorBlock.userInfo(fields)).data;
    expect(calls.single.uri.path, '/api/userInfo');
    expect(calls.single.queryParameters, {
      'userID': userId,
      'values': jsonEncode(fields),
    });
    expect(info.minutesSaved, 1.5);
    expect(info.viewCount, 5);
    expect(info.segmentCount, 2);
    expect((await SponsorBlock.uptimeStatus()).isSuccess, isTrue);
    expect(calls.skip(1).map((r) => r.uri.path), [
      '/api/ready',
      '/api/status/uptime',
    ]);
  });

  test('queries and submits portVideo bindings', () async {
    final get = await SponsorBlock.getPortVideo(bvid: 'BV1', cid: 7);
    expect(get.data, 'yt');
    expect(calls.single.queryParameters, {'videoID': 'BV1', 'cid': '7'});
    final post = await SponsorBlock.postPortVideo(
      bvid: 'BV1',
      cid: 7,
      ytbId: 'yt',
      videoDuration: 30,
    );
    expect(post.data, 'binding');
    expect(calls.last.data, {
      'bvID': 'BV1',
      'cid': '7',
      'ytbID': 'yt',
      'biliDuration': 30,
      'userID': userId,
    });
    expect(calls.map((r) => r.uri.path), everyElement('/api/portVideo'));
  });
}
