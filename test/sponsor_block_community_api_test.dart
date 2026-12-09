import 'dart:io';

import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/sponsor_block.dart';
import 'package:PiliPlus/models/common/sponsor_block/action_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/post_segment_model.dart';
import 'package:PiliPlus/common/widgets/pair.dart';
import 'package:PiliPlus/models_new/sponsor_block/segment_item.dart';
import 'package:PiliPlus/models_new/sponsor_block/user_info.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  test('community segment payload converts seconds and keeps UUID/action', () {
    final item = SegmentItemModel.fromCommunityJson({
      'videoID': 'BV1234567890',
      'startTime': 12.345,
      'endTime': 19.5,
      'category': 'sponsor',
      'actionType': 'skip',
      'UUID': 'community-segment-id',
    });
    expect(item.segment, [12345, 19500]);
    expect(item.category, 'sponsor');
    expect(item.actionType, 'skip');
    expect(item.uuid, 'community-segment-id');
  });

  test('community full-video and POI ranges follow community invariants', () {
    final full = SegmentItemModel.fromCommunityJson({
      'startTime': 0,
      'endTime': 0,
      'category': 'exclusive_access',
      'actionType': 'full',
      'UUID': 'full-id',
    });
    final poi = SegmentItemModel.fromCommunityJson({
      'startTime': 41,
      'endTime': 41,
      'category': 'poi_highlight',
      'actionType': 'poi',
      'UUID': 'poi-id',
    });
    expect(full.segment, [0, 0]);
    expect(poi.segment, [41000, 41000]);
    expect(
      () => SegmentItemModel.fromCommunityJson({
        'startTime': 5,
        'endTime': 4,
        'category': 'sponsor',
        'actionType': 'skip',
        'UUID': 'bad-id',
      }),
      throwsFormatException,
    );
  });

  test('community stats map lifetime submissions, skips and milliseconds', () {
    final info = UserInfo.fromCommunityJson({
      'lifetime': {'submissions': 9, 'skips': 24, 'savedMs': 90000},
    });
    expect(info.segmentCount, 9);
    expect(info.viewCount, 24);
    expect(info.minutesSaved, 1.5);
  });

  group('community SponsorBlock HTTP contract', () {
    late Directory temp;
    final calls =
        <
          (String method, String path, Map<String, dynamic> query, dynamic body)
        >[];
    int? statusOverride;

    setUpAll(() async {
      temp = await Directory.systemTemp.createTemp('pilinara_community_sb_');
      Hive.init(temp.path);
      GStorage.setting = await Hive.openBox<dynamic>('setting');
      GStorage.localCache = await Hive.openBox<dynamic>('localCache');
      Request();
      Request.dio.interceptors.insert(
        0,
        InterceptorsWrapper(
          onRequest: (options, handler) {
            calls.add((
              options.method,
              options.uri.path,
              options.queryParameters.cast<String, dynamic>(),
              options.data,
            ));
            dynamic data;
            if (options.uri.path.endsWith('/api/segments') &&
                options.method == 'GET') {
              data = [
                {
                  'startTime': 1,
                  'endTime': 2,
                  'category': 'sponsor',
                  'actionType': 'skip',
                  'UUID': 'seg-id',
                },
              ];
            } else if (options.uri.path.endsWith('/api/skipSegments') &&
                options.method == 'POST') {
              data = [
                {
                  'segment': [3, 4],
                  'category': 'selfpromo',
                  'actionType': 'skip',
                  'UUID': 'new-id',
                },
              ];
            } else if (options.uri.path.endsWith('/api/ready')) {
              data = {'ready': true, 'readOnly': false};
            } else if (options.uri.path.endsWith('/api/contributionStats')) {
              data = {
                'lifetime': {'submissions': 3, 'skips': 5, 'savedMs': 120000},
              };
            } else if (options.uri.path.endsWith('/api/skipSegments')) {
              data = [
                {
                  'startTime': 3,
                  'endTime': 4,
                  'category': 'selfpromo',
                  'actionType': 'skip',
                  'UUID': 'new-id',
                },
              ];
            } else if (options.uri.path.contains('/api/portVideo/')) {
              data = [
                {'bvID': 'BV1234567890', 'cid': '7', 'ytbID': 'abcdefghijk'},
              ];
            } else if (options.uri.path.endsWith('/api/portVideo')) {
              data = {'UUID': 'binding-id'};
            } else {
              data = {'ok': true};
            }
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: statusOverride ?? 200,
                data: statusOverride == null ? data : {'error': 'test outage'},
              ),
            );
          },
        ),
      );
    });

    tearDownAll(() async {
      Request.dio.interceptors.removeAt(0);
      await GStorage.localCache.close();
      await GStorage.setting.close();
      await temp.delete(recursive: true);
    });

    setUp(() {
      calls.clear();
      statusOverride = null;
    });

    test(
      'anonymous token is persisted per server and reset rotates it',
      () async {
        final defaultServer = Pref.blockServer;
        final defaultToken = Pref.communityToken;
        await GStorage.setting.put(
          SettingBoxKey.blockServer,
          'https://www.bsbsb.top',
        );
        expect(Pref.blockServer, defaultServer);
        expect(Pref.communityToken, defaultToken);

        await GStorage.setting.put(
          SettingBoxKey.blockServer,
          'https://segments.example',
        );
        expect(Pref.blockServer, 'https://segments.example/community');
        final customToken = Pref.communityToken;
        expect(customToken, isNot(defaultToken));
        await Pref.resetCommunityToken();
        expect(Pref.communityToken, isNot(customToken));

        await GStorage.setting.delete(SettingBoxKey.blockServer);
        expect(Pref.blockServer, defaultServer);
      },
    );

    test('readiness, read-only segment query and contribution stats use community routes', () async {
      expect((await SponsorBlock.uptimeStatus()).isSuccess, isTrue);
      final result = await SponsorBlock.getSkipSegments(
        bvid: 'BV1234567890',
        cid: 7,
      );
      expect(result.dataOrNull!.single.segment, [1000, 2000]);
      final info = await SponsorBlock.userInfo(userId: Pref.communityToken);
      expect(info.dataOrNull!.segmentCount, 3);
      final communityPath = Uri.parse(SponsorBlock.blockServer).path;
      expect(
        calls.map((e) => e.$2),
        containsAll([
          '$communityPath/api/ready',
          '$communityPath/api/segments',
          '$communityPath/api/contributionStats',
        ]),
      );
      expect(calls.firstWhere((e) => e.$2.endsWith('/api/segments')).$3, {
        'bv': 'BV1234567890',
        'cid': '7',
      });
      final statsCall = calls.firstWhere(
        (e) => e.$2.endsWith('/api/contributionStats'),
      );
      expect(statsCall.$1, 'POST');
      expect(statsCall.$4['token'], Pref.communityToken);
      expect(statsCall.$4['year'], DateTime.now().year);
    });

    test('a server outage reuses the exact video/part local cache', () async {
      final original = await SponsorBlock.getSkipSegments(
        bvid: 'BV1234567890',
        cid: 909,
      );
      expect(original.dataOrNull!.single.segment, [1000, 2000]);
      statusOverride = 503;
      final fallback = await SponsorBlock.getSkipSegments(
        bvid: 'BV1234567890',
        cid: 909,
      );
      expect(fallback.dataOrNull!.single.uuid, 'seg-id');
      expect(fallback.dataOrNull!.single.segment, [1000, 2000]);
    });

    test(
      'votes, viewed reports and submissions use independent UUID identity',
      () async {
        await SponsorBlock.voteOnSponsorTime(uuid: 'seg-id', type: 1);
        await SponsorBlock.viewedVideoSponsorTime('seg-id');
        final submission = await SponsorBlock.postSkipSegments(
          bvid: 'BV1234567890',
          cid: 7,
          videoDuration: 80,
          segments: [
            PostSegmentModel(
              segment: Pair(first: 2.0, second: 4.0),
              category: SegmentType.sponsor,
              actionType: ActionType.skip,
            ),
          ],
        );
        expect(submission.dataOrNull!.single.segment, [3000, 4000]);
        final vote = calls.firstWhere(
          (e) => e.$2.endsWith('/api/voteOnSponsorTime'),
        );
        expect(vote.$4, containsPair('token', Pref.communityToken));
        expect(vote.$4, containsPair('UUID', 'seg-id'));
        final report = calls.firstWhere(
          (e) => e.$2.endsWith('/api/viewedVideoSponsorTime'),
        );
        expect(report.$4, {'UUID': 'seg-id'});
        final post = calls.firstWhere(
          (e) => e.$2.endsWith('/api/skipSegments') && e.$1 == 'POST',
        );
        expect(post.$4['token'], Pref.communityToken);
        expect(post.$4['videoID'], 'BV1234567890');
        expect(post.$4['segments'], [
          {
            'segment': [2, 4],
            'category': 'sponsor',
            'actionType': 'skip',
          },
        ]);
        expect(
          RegExp(r'^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$')
              .hasMatch(Pref.communityToken),
          isTrue,
        );
      },
    );

    test(
      'port-video lookup hashes BV prefix and binds verified YouTube source',
      () async {
        final found = await SponsorBlock.getPortVideo(
          bvid: 'BV1234567890',
          cid: 7,
        );
        expect(found.dataOrNull, 'abcdefghijk');
        expect(calls.last.$2, matches(RegExp(r'/api/portVideo/[a-f0-9]{4}$')));
        final posted = await SponsorBlock.postPortVideo(
          bvid: 'BV1234567890',
          cid: 7,
          ytbId: 'abcdefghijk',
          videoDuration: 90,
        );
        expect(posted.dataOrNull, 'binding-id');
        final request = calls.last.$4;
        expect(request['token'], Pref.communityToken);
        expect(request['pageSource'], 'abcdefghijk');
        expect(request['biliDuration'], 90);
      },
    );
  });
}
