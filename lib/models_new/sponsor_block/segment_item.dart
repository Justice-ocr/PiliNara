import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/utils/extension/iterable_ext.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

class SegmentItemModel {
  String? cid;
  String category;
  String? actionType;
  List<int> segment;
  String uuid;
  num? videoDuration;
  int? votes;

  SegmentItemModel({
    this.cid,
    required this.category,
    this.actionType,
    required this.segment,
    required this.uuid,
    this.videoDuration,
    this.votes,
  });

  factory SegmentItemModel.fromJson(Map<String, dynamic> json) =>
      SegmentItemModel(
        cid: json["cid"],
        category: json["category"],
        actionType: json["actionType"],
        segment: (json["segment"] as List)
            .map((e) => ((e as num) * 1000).round())
            .toList(),
        uuid: json["UUID"],
        videoDuration: json["videoDuration"] == null
            ? null
            : (json["videoDuration"] as num) * 1000,
        votes: json["votes"],
      );

  factory SegmentItemModel.fromCommunityJson(Map<String, dynamic> json) {
    final communitySegment = json['segment'];
    final start =
        json['startTime'] ??
        (communitySegment is List && communitySegment.isNotEmpty
            ? communitySegment[0]
            : null);
    final end =
        json['endTime'] ??
        (communitySegment is List && communitySegment.length > 1
            ? communitySegment[1]
            : start);
    final category = json['category'];
    final action = json['actionType'];
    final uuid = json['UUID'];
    if (start is! num ||
        end is! num ||
        category is! String ||
        !SegmentType.values.any((item) => item.name == category) ||
        action is! String ||
        !const {'skip', 'mute', 'full', 'poi'}.contains(action) ||
        uuid is! String ||
        uuid.isEmpty ||
        !start.isFinite ||
        !end.isFinite ||
        start < 0 ||
        end < 0 ||
        (action == 'full' && (start != 0 || end != 0)) ||
        (action == 'poi' && start != end) ||
        (!const {'full', 'poi'}.contains(action) && end <= start)) {
      throw const FormatException('社区片段格式或范围无效');
    }
    return SegmentItemModel(
      cid: json['cid']?.toString(),
      category: category,
      actionType: action,
      segment: [(start * 1000).round(), (end * 1000).round()],
      uuid: uuid,
      videoDuration: json['videoDuration'] is num
          ? (json['videoDuration'] as num) * 1000
          : null,
      votes: json['votes'] is int ? json['votes'] as int : null,
    );
  }

  factory SegmentItemModel.fromPgcJson(
    Map<String, dynamic> json,
    num? videoDuration,
  ) => SegmentItemModel(
    category: switch (json['clipType']) {
      'CLIP_TYPE_OP' => SegmentType.intro.name,
      'CLIP_TYPE_ED' => SegmentType.outro.name,
      _ => SegmentType.sponsor.name,
    },
    segment: [
      ((json['start'] as num) * 1000).round(),
      ((json['end'] as num) * 1000).round(),
    ],
    uuid: '',
    videoDuration: videoDuration,
  );

  Map<String, dynamic> toJson() => {
    'cid': ?cid,
    'category': category,
    'actionType': ?actionType,
    'segment': segment,
    'UUID': uuid,
    'videoDuration': ?videoDuration,
    'votes': ?votes,
  };

  factory SegmentItemModel.fromNormalizedJson(Map<String, dynamic> json) =>
      SegmentItemModel(
        cid: json["cid"],
        category: json["category"],
        actionType: json["actionType"],
        segment: (json["segment"] as List).fromCast<int>(),
        uuid: json["UUID"],
        videoDuration: json["videoDuration"],
        votes: json["votes"],
      );

  static List<SegmentItemModel>? fromCache(dynamic segments) {
    if (segments == null) return null;
    try {
      return (segments as List?)
          ?.map((e) => SegmentItemModel.fromNormalizedJson(e))
          .toList();
    } catch (_) {
      if (kDebugMode) rethrow;
    }
    return null;
  }
}
