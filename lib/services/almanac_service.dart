import 'package:chinese_lunar_almanac/chinese_lunar_almanac.dart';

abstract final class AlmanacService {
  static const _calendar = HuangliCalendar(timezone: 8);
  static final Map<int, HuangliDay> _cache = {};
  static const _zodiac = [
    '鼠',
    '牛',
    '虎',
    '兔',
    '龙',
    '蛇',
    '马',
    '羊',
    '猴',
    '鸡',
    '狗',
    '猪',
  ];
  static const _festivalAliases = {
    '元旦': '元旦',
    '春节': '春节',
    '元宵节': '元宵',
    '清明节': '清明',
    '劳动节': '劳动节',
    '国际劳动节': '劳动节',
    '儿童节': '儿童节',
    '端午节': '端午',
    '七夕节': '七夕',
    '中秋节': '中秋',
    '国庆节': '国庆',
    '重阳节': '重阳',
    '腊八节': '腊八',
    '除夕': '除夕',
    '小年': '小年',
    '教师节': '教师节',
    '母亲节': '母亲节',
    '父亲节': '父亲节',
    '中国人民解放军建军节': '建军节',
  };

  static HuangliDay day(DateTime date) {
    final key = date.year * 10000 + date.month * 100 + date.day;
    return _cache.putIfAbsent(
      key,
      () => _calendar.getDay(date.year, date.month, date.day),
    );
  }

  static String lunarCellLabel(DateTime date) {
    final info = day(date);
    if (info.solarTerm != null) return info.solarTerm!;
    for (final festival in info.festivals) {
      final alias = _festivalAliases[festival];
      if (alias != null) return alias;
    }
    final lunar = info.lunarDate as LunarDate;
    if (lunar.day == 1) {
      return '${lunar.isLeap ? '闰' : ''}${lunar.monthNameStr}月';
    }
    return lunar.dayName;
  }

  static bool isCalendarHighlight(DateTime date) {
    final info = day(date);
    return info.solarTerm != null ||
        info.festivals.any(_festivalAliases.containsKey);
  }

  static String lunarDate(HuangliDay info) {
    final lunar = info.lunarDate as LunarDate;
    return '${lunar.isLeap ? '闰' : ''}${lunar.monthNameStr}月${lunar.dayName}';
  }

  static String zodiac(HuangliDay info) {
    return _zodiac[info.yearGanZhi.zhi.index];
  }

  static List<String> suitable(HuangliDay info, {int limit = 6}) {
    return info.yiJi
        .getSuitableLabels(mask: AlmanacActivity.civilian37)
        .take(limit)
        .toList();
  }

  static List<String> taboo(HuangliDay info, {int limit = 6}) {
    return info.yiJi
        .getTabooLabels(mask: AlmanacActivity.civilian37)
        .take(limit)
        .toList();
  }
}
