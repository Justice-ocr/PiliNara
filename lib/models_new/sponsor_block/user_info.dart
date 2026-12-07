import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:PiliPlus/utils/num_utils.dart';

class UserInfo {
  final int viewCount;
  final double minutesSaved;
  final int segmentCount;

  const UserInfo({
    required this.viewCount,
    required this.minutesSaved,
    required this.segmentCount,
  });

  factory UserInfo.fromJson(Map<String, dynamic> json) => UserInfo(
    viewCount: json['viewCount'],
    minutesSaved: (json['minutesSaved'] as num).toDouble(),
    segmentCount: json['segmentCount'],
  );

  factory UserInfo.fromCommunityJson(Map<String, dynamic> json) {
    final lifetime = json['lifetime'];
    if (lifetime is! Map) throw const FormatException('缺少 lifetime 贡献数据');
    return UserInfo(
      viewCount: (lifetime['skips'] as num?)?.round() ?? 0,
      minutesSaved: ((lifetime['savedMs'] as num?) ?? 0) / 60000,
      segmentCount: (lifetime['submissions'] as num?)?.round() ?? 0,
    );
  }

  @override
  String toString() {
    String minutes = DurationUtils.formatTimeDuration(
      Duration(minutes: minutesSaved.round()),
    );
    if (minutes.isEmpty) {
      minutes = '0分钟';
    }
    return ('您提交了 ${NumUtils.formatPositiveDecimal(segmentCount)} 个片段\n'
        '您的片段被社区跳过 ${NumUtils.formatPositiveDecimal(viewCount)} 次\n'
        '($minutes 的生命)');
  }
}
