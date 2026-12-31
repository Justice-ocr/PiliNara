import 'package:PiliPlus/utils/accounts/account.dart';
import 'dart:convert' show utf8;

import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/sponsor_block_api.dart';
import 'package:PiliPlus/models/common/sponsor_block/post_segment_model.dart';
import 'package:PiliPlus/models_new/sponsor_block/segment_item.dart';
import 'package:PiliPlus/models_new/sponsor_block/user_info.dart';
import 'package:PiliPlus/services/logger.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

/// Client for the community-maintained BilibiliSponsorBlock API.
/// Read endpoints use /community/api/segments; all writes carry a dedicated
/// per-install UUID token and are translated at this boundary only.
abstract final class SponsorBlock {
  static String get blockServer => Pref.blockServer;
  static String get _base => blockServer.replaceAll(RegExp(r'/+$'), '');
  static String _api(String path) => '$_base/api/$path';

  static String _cacheKey(String bvid, int cid) =>
      'communitySponsorBlockSegments:$_base:$bvid:$cid';

  static List<SegmentItemModel>? _cachedSegments(String bvid, int cid) {
    final key = _cacheKey(bvid, cid);
    final cached = GStorage.localCache.get(key);
    if (cached is! Map ||
        cached['fetchedAt'] is! int ||
        DateTime.now().millisecondsSinceEpoch - (cached['fetchedAt'] as int) >
            const Duration(hours: 1).inMilliseconds ||
        cached['segments'] is! List) {
      return null;
    }
    try {
      return (cached['segments'] as List)
          .map(
            (item) => SegmentItemModel.fromNormalizedJson(
              (item as Map).cast<String, dynamic>(),
            ),
          )
          .toList();
    } catch (_) {
      GStorage.localCache.delete(key);
      return null;
    }
  }

  static Future<void> _cacheSegments(
    String bvid,
    int cid,
    List<SegmentItemModel> segments,
  ) async {
    final key = _cacheKey(bvid, cid);
    if (segments.isEmpty) {
      await GStorage.localCache.delete(key);
    } else {
      await GStorage.localCache.put(key, {
        'fetchedAt': DateTime.now().millisecondsSinceEpoch,
        'segments': segments.map((item) => item.toJson()).toList(),
      });
    }
  }

  static Options get options => Options(
    extra: {'account': const NoAccount()},
    followRedirects: false,
    receiveTimeout: const Duration(seconds: 8),
    sendTimeout: const Duration(seconds: 8),
    validateStatus: (status) => status != null,
  );

  static String _endpointLabel(Uri uri) =>
      '${uri.host}${uri.hasPort ? ':${uri.port}' : ''}${uri.path}';

  static void _logTransportFailure(String operation, Object error) {
    final kind = error is DioException ? error.type.name : error.runtimeType;
    logger.e('[SponsorBlock] $operation transport failure: $kind');
  }

  static Error _error(Response response) {
    final request = response.requestOptions;
    logger.e(
      '[SponsorBlock] ${request.method} ${_endpointLabel(request.uri)} '
      'HTTP ${response.statusCode ?? 'no-status'}',
    );
    final data = response.data;
    final message = data is Map
        ? (data['error'] ?? data['message'] ?? data['detail'])?.toString()
        : data is String && data.isNotEmpty
        ? data
        : null;
    final status = response.statusCode;
    final fallback = switch (status) {
      400 => '请求参数无效',
      403 => '社区服务拒绝请求',
      404 => '未找到相关数据',
      405 => '请求或重复操作不受支持',
      409 => '数据已存在或发生冲突',
      422 => '提交的数据未通过验证',
      429 => '操作太频繁，请稍后再试',
      500 || 502 || 503 => '社区服务暂不可用',
      _ => response.statusMessage ?? '请求失败',
    };
    return Error(
      message == null ? fallback : '$fallback：$message',
      code: status,
    );
  }

  static List<SegmentItemModel> _parseSegments(dynamic data) {
    if (data is! List) throw const FormatException('社区返回的片段不是列表');
    final segments = <SegmentItemModel>[];
    for (final item in data) {
      if (item is! Map) continue;
      try {
        segments.add(
          SegmentItemModel.fromCommunityJson(item.cast<String, dynamic>()),
        );
      } on FormatException {
        // Unknown categories/actions and invalid ranges must not poison playback.
      } on TypeError {
        // Ignore malformed individual rows, preserving any valid segments.
      }
    }
    return segments;
  }

  static Future<LoadingState<List<SegmentItemModel>>> getSkipSegments({
    required String bvid,
    required int cid,
  }) async {
    try {
      final res = await Request().get(
        _api(SponsorBlockApi.segments),
        queryParameters: {'bv': bvid, 'cid': cid.toString()},
        options: options,
      );
      if (res.statusCode == 200) {
        try {
          final segments = _parseSegments(res.data);
          await _cacheSegments(bvid, cid, segments);
          logger.i(
            '[SponsorBlock] GET /api/segments HTTP 200, '
            '${segments.length} segments',
          );
          return Success(segments);
        } on FormatException catch (e) {
          logger.e('[SponsorBlock] Invalid segment response: $e');
          return Error('社区片段数据无效：$e');
        } on TypeError catch (e) {
          logger.e('[SponsorBlock] Invalid segment response: $e');
          return Error('社区片段数据无效：$e');
        }
      }
      if (res.statusCode == 429 || (res.statusCode ?? 0) >= 500) {
        final cached = _cachedSegments(bvid, cid);
        if (cached != null) {
          logger.w(
            '[SponsorBlock] GET /api/segments HTTP ${res.statusCode}; '
            'using cached segments',
          );
          return Success(cached);
        }
      }
      return _error(res);
    } catch (e) {
      _logTransportFailure('GET /api/segments', e);
      final cached = _cachedSegments(bvid, cid);
      if (cached != null) {
        logger.w('[SponsorBlock] GET transport failure; using cached segments');
        return Success(cached);
      }
      return Error('连接社区片段服务失败：$e');
    }
  }

  static Future<LoadingState<void>> voteOnSponsorTime({
    required String uuid,
    int? type,
    String? category,
  }) async {
    assert((type == null) != (category == null));
    try {
      final res = await Request().post(
        _api(SponsorBlockApi.voteOnSponsorTime),
        data: {
          'token': Pref.communityToken,
          'UUID': uuid,
          if (type != null) 'type': type,
          if (category != null) 'category': category,
        },
        options: options,
      );
      if (res.statusCode == 200) return const Success(null);
      return _error(res);
    } catch (e) {
      return Error('社区投票失败：$e');
    }
  }

  static Future<LoadingState<void>> viewedVideoSponsorTime(String uuid) async {
    try {
      final res = await Request().post(
        _api(SponsorBlockApi.viewedVideoSponsorTime),
        data: {'UUID': uuid},
        options: options,
      );
      if (res.statusCode == 200) return const Success(null);
      return _error(res);
    } catch (e) {
      return Error('记录社区片段观看失败：$e');
    }
  }

  static Future<LoadingState<void>> uptimeStatus() async {
    try {
      final res = await Request().get(
        _api(SponsorBlockApi.ready),
        options: options,
      );
      if (res.statusCode == 200 &&
          res.data is Map &&
          res.data['ready'] == true) {
        return const Success(null);
      }
      return _error(res);
    } catch (e) {
      return Error('连接社区服务失败：$e');
    }
  }

  static Future<LoadingState<UserInfo>> userInfo({String? userId}) async {
    try {
      final res = await Request().post(
        _api(SponsorBlockApi.contributionStats),
        data: {
          'token': userId ?? Pref.communityToken,
          'year': DateTime.now().year,
        },
        options: options,
      );
      if (res.statusCode == 200 && res.data is Map<String, dynamic>) {
        try {
          return Success(UserInfo.fromCommunityJson(res.data));
        } catch (e) {
          return Error('社区贡献数据无效：$e');
        }
      }
      return _error(res);
    } catch (e) {
      return Error('读取社区贡献统计失败：$e');
    }
  }

  static Future<LoadingState<List<SegmentItemModel>>> postSkipSegments({
    required String bvid,
    required int cid,
    required double videoDuration,
    required List<PostSegmentModel> segments,
  }) async {
    try {
      final res = await Request().post(
        _api(SponsorBlockApi.skipSegments),
        data: {
          'token': Pref.communityToken,
          'videoID': bvid,
          'cid': cid.toString(),
          'videoDuration': videoDuration,
          'segments': segments
              .map(
                (item) => {
                  'segment': [item.segment.first, item.segment.second],
                  'category': item.wireCategory,
                  'actionType': item.actionType.name,
                },
              )
              .toList(),
        },
        options: options,
      );
      if (res.statusCode == 200) {
        try {
          final result = _parseSegments(res.data);
          logger.i(
            '[SponsorBlock] POST /api/skipSegments HTTP 200, '
            '${result.length} segments returned',
          );
          return Success(result);
        } catch (e) {
          logger.e('[SponsorBlock] Invalid submission response: $e');
          return Error('社区投稿响应无效：$e');
        }
      }
      return _error(res);
    } catch (e) {
      _logTransportFailure('POST /api/skipSegments', e);
      return Error('社区投稿失败：$e');
    }
  }

  static String _videoHashPrefix(String bvid) =>
      sha256.convert(utf8.encode(bvid)).toString().substring(0, 4);

  static Future<LoadingState<String>> getPortVideo({
    required String bvid,
    required int cid,
  }) async {
    try {
      final res = await Request().get(
        _api('${SponsorBlockApi.portVideo}/${_videoHashPrefix(bvid)}'),
        options: options,
      );
      if (res.statusCode == 200 && res.data is List) {
        for (final item in res.data as List) {
          if (item is Map &&
              item['bvID'] == bvid &&
              item['cid'].toString() == cid.toString() &&
              item['ytbID'] is String) {
            return Success(item['ytbID'] as String);
          }
        }
        return const Error('未找到搬运视频绑定', code: 404);
      }
      return _error(res);
    } catch (e) {
      return Error('查询搬运视频绑定失败：$e');
    }
  }

  static Future<LoadingState<String>> postPortVideo({
    required String bvid,
    required int cid,
    required String ytbId,
    required int videoDuration,
  }) async {
    try {
      final res = await Request().post(
        _api(SponsorBlockApi.portVideo),
        data: {
          'token': Pref.communityToken,
          'bvID': bvid,
          'cid': cid.toString(),
          'ytbID': ytbId,
          'biliDuration': videoDuration,
          'pageSource': ytbId,
        },
        options: options,
      );
      if (res.statusCode == 200 &&
          res.data is Map &&
          res.data['UUID'] is String) {
        return Success(res.data['UUID'] as String);
      }
      return _error(res);
    } catch (e) {
      return Error('提交搬运视频绑定失败：$e');
    }
  }
}
