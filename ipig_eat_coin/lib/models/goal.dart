import 'dart:math' as math;

import 'money.dart';
import 'recurring.dart';

/// Kiểu tiết kiệm. Các thử thách dùng bảng ô: mỗi ô là một khoản cố định, chạm để bỏ tiền.
enum GoalKind { flexible, week52, envelope100, penny365, noSpend30, custom }

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Số ngày lịch từ [a] đến [b]. Tính theo UTC để ngày đổi giờ mùa hè không làm lệch.
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

class Entry {
  const Entry({required this.id, required this.amount, required this.at, this.note = '', this.slot});
  final String id;

  /// Dương là bỏ vào, âm là lấy ra.
  final int amount;
  final DateTime at;
  final String note;

  /// Ô số mấy trong thử thách (từ 1).
  final int? slot;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'at': at.toIso8601String(),
        if (note.isNotEmpty) 'note': note,
        if (slot != null) 'slot': slot,
      };

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
      id: j['id'] as String,
      amount: j['amount'] as int,
      at: DateTime.parse(j['at'] as String),
      note: j['note'] as String? ?? '',
      slot: j['slot'] as int?);
}

/// Một heo đất. Bất biến: mỗi thay đổi tạo ra bản mới.
class Goal {
  Goal({
    required this.id,
    required this.name,
    required this.target,
    required this.currencyCode,
    required DateTime start,
    required DateTime end,
    this.kind = GoalKind.flexible,
    this.unitAmount = 0,
    this.skin = 0,
    this.outfit = 0,
    this.reverse = false,
    this.boxes = const [],
    this.photo,
    this.recurring,
    this.finishedAt,
    List<Entry> entries = const [],
  })  : start = dayOf(start),
        end = dayOf(end),
        entries = List.unmodifiable(entries);

  final String id;
  final String name;
  final int target;
  final String currencyCode;
  final DateTime start;

  /// Ngày cuối cùng còn được bỏ tiền (tính cả ngày này).
  final DateTime end;
  final GoalKind kind;

  /// Bước tiền của thử thách, xem [slotValue].
  final int unitAmount;
  final int skin;
  final int outfit;

  /// Thử thách chạy ngược: ô đầu lớn nhất, nhẹ dần về cuối.
  final bool reverse;

  /// Thử thách tự tạo: số tiền của từng ô.
  final List<int> boxes;

  /// Tên file ảnh (không kèm thư mục, vì iOS đổi đường dẫn app sau mỗi lần cập nhật).
  final String? photo;
  final Recurring? recurring;

  /// Đã đập heo.
  final DateTime? finishedAt;
  final List<Entry> entries;

  static int slotsOf(GoalKind k) => switch (k) {
        GoalKind.flexible || GoalKind.custom => 0,
        GoalKind.week52 => 52,
        GoalKind.envelope100 => 100,
        GoalKind.penny365 => 365,
        GoalKind.noSpend30 => 30,
      };

  /// Mỗi ô ứng với mấy ngày.
  static int _slotDays(GoalKind k) => k == GoalKind.week52 ? 7 : 1;

  /// Ô số [n] đáng giá bao nhiêu: tăng dần, riêng 30 ngày không mua sắm thì ô nào cũng như nhau.
  static int valueOf(GoalKind k, int n, int unit) => k == GoalKind.noSpend30 ? unit : n * unit;
  int slotValue(int n) => kind == GoalKind.custom ? boxes[n - 1] : valueOf(kind, reverse ? slots + 1 - n : n, unitAmount);

  static int _sumTo(GoalKind k, int n, int unit) => k == GoalKind.noSpend30 ? n * unit : n * (n + 1) ~/ 2 * unit;

  static int challengeTarget(GoalKind k, int unit) => _sumTo(k, slotsOf(k), unit);

  static DateTime challengeEnd(GoalKind k, DateTime start) => addDays(start, slotsOf(k) * _slotDays(k) - 1);

  /// Thử thách có ô định sẵn cho từng ngày/tuần. Phong bì và ô tự tạo thì chọn ô nào cũng được.
  bool get hasSchedule => isChallenge && kind != GoalKind.envelope100 && kind != GoalKind.custom;

  String slotName(int n) => switch (kind) {
        GoalKind.week52 => 'Week $n',
        GoalKind.envelope100 => 'Envelope $n',
        GoalKind.custom => 'Box $n',
        _ => 'Day $n',
      };

  Currency get currency => Currency.of(currencyCode);
  bool get isChallenge => kind != GoalKind.flexible;
  int get slots => kind == GoalKind.custom ? boxes.length : slotsOf(kind);

  late final int saved = entries.fold(0, (s, e) => s + e.amount);
  int get remaining => math.max(0, target - saved);
  bool get reached => saved >= target;
  double get progress => target <= 0 ? 0 : (saved / target).clamp(0.0, 1.0);

  late final Set<int> filledSlots = {
    for (final e in entries)
      if (e.slot != null) e.slot!
  };

  /// Số ngày còn lại, tính cả hôm nay. 0 hoặc âm là đã quá hạn.
  int daysLeft(DateTime now) => daysBetween(now, end) + 1;

  int depositedOn(DateTime day) => entries
      .where((e) => e.amount > 0 && daysBetween(e.at, day) == 0)
      .fold(0, (s, e) => s + e.amount);

  static int _ceilDiv(int a, int b) => (a + b - 1) ~/ b;

  /// Mức cần bỏ của ngày hôm nay: chia đều phần còn thiếu cho số ngày còn lại.
  /// Hôm nay bỏ thêm thì mai cần ít đi, hôm nay bỏ thiếu thì mai cần nhiều hơn.
  int quotaToday(DateTime now) =>
      _ceilDiv(remaining + depositedOn(now), math.max(1, daysLeft(now)));

  int leftToday(DateTime now) =>
      reached ? 0 : (quotaToday(now) - depositedOn(now)).clamp(0, remaining);

  /// Mức cần bỏ vào một ngày sắp tới nếu từ giờ tới đó không bỏ gì. 0 nếu đã xong hoặc quá hạn.
  int quotaOn(DateTime day) {
    final left = daysBetween(day, end) + 1;
    return remaining == 0 || left <= 0 ? 0 : _ceilDiv(remaining, left);
  }

  /// Ô của ngày [day] trong thử thách có lịch (từ 1).
  int slotOn(DateTime day) => (daysBetween(start, day) ~/ _slotDays(kind) + 1).clamp(1, math.max(1, slots));

  /// Heo hôm nay đã no chưa.
  bool fedToday(DateTime now) => switch (kind) {
        _ when reached => true,
        GoalKind.flexible => leftToday(now) == 0,
        GoalKind.envelope100 => depositedOn(now) > 0,
        // Hạn do người dùng đặt nên không nhất thiết ngày nào cũng phải mở một ô.
        GoalKind.custom => depositedOn(now) > 0 || aheadBy(addDays(now, 1)) >= 0,
        _ => filledSlots.contains(slotOn(now)),
      };

  /// Nhanh (+) hay chậm (-) so với kế hoạch tính tới hết hôm qua.
  int aheadBy(DateTime now) {
    final elapsed = daysBetween(start, now);
    if (hasSchedule) {
      final n = (elapsed ~/ _slotDays(kind)).clamp(0, slots);
      final due = reverse ? target - _sumTo(kind, slots - n, unitAmount) : _sumTo(kind, n, unitAmount);
      return saved - due;
    }
    final total = daysBetween(start, end) + 1;
    return saved - target * elapsed.clamp(0, total) ~/ total;
  }

  /// Số ngày liên tiếp có bỏ tiền. Hôm nay chưa bỏ thì chuỗi của hôm qua vẫn còn.
  int streak(DateTime now) => streakOf([this], now);

  static int streakOf(Iterable<Goal> goals, DateTime now) {
    final days = {
      for (final g in goals)
        for (final e in g.entries)
          if (e.amount > 0) dayOf(e.at)
    };
    var d = dayOf(now);
    if (!days.contains(d)) d = addDays(d, -1);
    var n = 0;
    while (days.contains(d)) {
      n++;
      d = addDays(d, -1);
    }
    return n;
  }

  /// Ngày dự kiến xong nếu giữ nhịp trung bình từ đầu tới giờ.
  DateTime? projectedEnd(DateTime now) {
    if (reached || saved <= 0) return null;
    final elapsed = math.max(1, daysBetween(start, now) + 1);
    final days = (remaining * elapsed / saved).ceil();
    return days > 36500 ? null : addDays(now, days);
  }

  Goal copyWith({
    String? name,
    int? target,
    String? currencyCode,
    DateTime? end,
    int? skin,
    int? outfit,
    String? Function()? photo,
    Recurring? Function()? recurring,
    DateTime? finishedAt,
    List<Entry>? entries,
  }) =>
      Goal(
        id: id,
        name: name ?? this.name,
        target: target ?? this.target,
        currencyCode: currencyCode ?? this.currencyCode,
        start: start,
        end: end ?? this.end,
        kind: kind,
        unitAmount: unitAmount,
        reverse: reverse,
        boxes: boxes,
        skin: skin ?? this.skin,
        outfit: outfit ?? this.outfit,
        photo: photo == null ? this.photo : photo(),
        recurring: recurring == null ? this.recurring : recurring(),
        finishedAt: finishedAt ?? this.finishedAt,
        entries: entries ?? this.entries,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'target': target,
        'currency': currencyCode,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'kind': kind.name,
        'unit': unitAmount,
        'skin': skin,
        'outfit': outfit,
        if (reverse) 'reverse': true,
        if (boxes.isNotEmpty) 'boxes': boxes,
        if (photo != null) 'photo': photo,
        if (recurring != null) 'recurring': recurring!.toJson(),
        if (finishedAt != null) 'finishedAt': finishedAt!.toIso8601String(),
        'entries': [for (final e in entries) e.toJson()],
      };

  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
        id: j['id'] as String,
        name: j['name'] as String,
        target: j['target'] as int,
        currencyCode: j['currency'] as String,
        start: DateTime.parse(j['start'] as String),
        end: DateTime.parse(j['end'] as String),
        kind: GoalKind.values.byName(j['kind'] as String),
        unitAmount: j['unit'] as int? ?? 0,
        skin: j['skin'] as int? ?? 0,
        outfit: j['outfit'] as int? ?? 0,
        reverse: j['reverse'] as bool? ?? false,
        boxes: (j['boxes'] as List? ?? const []).cast<int>(),
        photo: j['photo'] as String?,
        recurring: j['recurring'] == null ? null : Recurring.fromJson(j['recurring'] as Map<String, dynamic>),
        finishedAt: j['finishedAt'] == null ? null : DateTime.parse(j['finishedAt'] as String),
        entries: [for (final e in j['entries'] as List) Entry.fromJson(e as Map<String, dynamic>)],
      );
}
