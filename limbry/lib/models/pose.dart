import 'dart:math' as math;
import 'dart:ui';

/// Khung xương 2D. Đơn vị xấp xỉ mét, mặt sàn ở y = 0, y hướng LÊN, nhân vật nhìn sang phải.
/// Chỉ cần nói hông, độ nghiêng thân, bàn tay, cổ chân; khuỷu và gối tự tính (IK) nên
/// bàn chân không bị trượt khi chuyển động.
class Bones {
  static const thigh = .44, shin = .43, torso = .50, upperArm = .28, forearm = .26, shoulderDrop = .04;
  static const head = .105, neck = .165;
}

/// Bộ phận dùng để khoanh chỗ sai và để tra "tôi thấy đau ở đâu".
enum Spot { neck, shoulder, elbow, wrist, back, hip, knee, foot }

class Pose {
  const Pose({
    required this.hip,
    this.lean = 0,
    this.torso = Bones.torso,
    this.bend = 0,
    this.head = 0,
    required this.handN,
    Offset? handF,
    this.footN = const Offset(.02, .07),
    this.footF = const Offset(-.02, .07),
    this.toeN = 0,
    this.toeF,
    this.kneeN,
    this.kneeF,
  }) : handF = handF ?? handN;

  final Offset hip;

  /// Độ nghiêng thân so với phương thẳng đứng, dương là ngả về trước.
  final double lean;
  final double torso;

  /// Độ cong lưng: dương là gù, âm là võng.
  final double bend;

  /// Đầu cúi (dương) hay ngửa (âm) so với thân.
  final double head;
  final Offset handN, handF, footN, footF;

  /// Hướng bàn chân, 0 là bằng phẳng.
  final double toeN;
  final double? toeF;

  /// Gối đặt sẵn, chỉ dùng cho hình nhìn thẳng (đùi bị rút ngắn theo phối cảnh).
  final Offset? kneeN, kneeF;
}

/// Các khớp sau khi tính xong.
class Joints {
  Offset hip = Offset.zero, neck = Offset.zero, shoulderN = Offset.zero, shoulderF = Offset.zero;
  Offset hipN = Offset.zero, hipF = Offset.zero;
  Offset elbowN = Offset.zero, elbowF = Offset.zero, handN = Offset.zero, handF = Offset.zero;
  Offset kneeN = Offset.zero, kneeF = Offset.zero, footN = Offset.zero, footF = Offset.zero;
  Offset head = Offset.zero, up = Offset.zero, face = Offset.zero;
  double toeN = 0, toeF = 0, bend = 0;

  /// Điểm giữa lưng, lệch theo độ cong.
  Offset get spine => Offset.lerp(hip, neck, .5)! + Offset(-up.dy, up.dx) * bend;

  Offset at(Spot s) => switch (s) {
        Spot.neck => Offset.lerp(neck, head, .5)!,
        Spot.shoulder => shoulderN,
        Spot.elbow => elbowN,
        Spot.wrist => handN,
        Spot.back => spine,
        Spot.hip => hip,
        Spot.knee => kneeN,
        Spot.foot => footN,
      };
}

Offset _dir(double deg) => Offset(math.sin(deg * math.pi / 180), math.cos(deg * math.pi / 180));
double _mix(double a, double b, double t) => a + (b - a) * t;

/// Khớp giữa của một chi hai đốt. [side] chọn phía gập. Trả về (khớp giữa, đầu chi sau khi kẹp tầm với).
(Offset, Offset) solve(Offset from, Offset to, double a, double b, double side) {
  var d = to - from;
  final reach = a + b - .001, len = d.distance;
  if (len < .001) return (from + Offset(0, -a), from);
  final dir = d / len;
  final l = len.clamp((a - b).abs() + .001, reach);
  final end = len > reach ? from + dir * reach : to;
  final x = (a * a - b * b + l * l) / (2 * l);
  final h = math.sqrt(math.max(0, a * a - x * x));
  return (from + dir * x + Offset(-dir.dy, dir.dx) * h * side, end);
}

Joints jointsOf(Pose a, Pose b, double t, {bool front = false, bool swing = false}) {
  final j = Joints();
  Offset o(Offset p, Offset q) => Offset.lerp(p, q, t)!;
  j.hip = o(a.hip, b.hip);
  final len = _mix(a.torso, b.torso, t);
  final lean = _mix(a.lean, b.lean, t);
  j.up = _dir(lean);
  j.neck = j.hip + j.up * len;
  j.bend = _mix(a.bend, b.bend, t);
  // Lưng gù thì vai đổ thêm về trước cho cong tự nhiên.
  final headDir = _dir(lean + _mix(a.head, b.head, t) + j.bend * 90);
  j.head = j.neck + headDir * Bones.neck;
  j.face = Offset(headDir.dy, -headDir.dx);
  final mid = j.neck - j.up * Bones.shoulderDrop;
  final sw = front ? .18 : 0.0, hw = front ? .09 : 0.0;
  j.shoulderN = mid + Offset(sw, 0);
  j.shoulderF = mid - Offset(sw, 0);
  j.hipN = j.hip + Offset(hw, 0);
  j.hipF = j.hip - Offset(hw, 0);

  Offset hand(Offset p, Offset q, bool near) {
    if (!swing) return o(p, q);
    // Tay vung theo cung tròn quanh vai thay vì đi đường thẳng cắt qua thân.
    Offset shoulder(Pose s) => s.hip + _dir(s.lean) * (s.torso - Bones.shoulderDrop) + Offset(near ? sw : -sw, 0);
    final u = p - shoulder(a), v = q - shoulder(b);
    var turn = v.direction - u.direction;
    // Đi qua phía trước (nhìn nghiêng) hoặc phía ngoài (nhìn thẳng), không quay ngược qua lưng.
    if (turn > math.pi) turn -= 2 * math.pi;
    if (turn < -math.pi) turn += 2 * math.pi;
    return (near ? j.shoulderN : j.shoulderF) +
        Offset.fromDirection(u.direction + turn * t, _mix(u.distance, v.distance, t));
  }

  final hn = hand(a.handN, b.handN, true), hf = hand(a.handF, b.handF, false);
  double side(Offset s, Offset h, double out) => front ? ((h - s).dy <= 0 ? out : -out) : -1;
  final s1 = solve(j.shoulderN, hn, Bones.upperArm, Bones.forearm, side(j.shoulderN, hn, 1));
  j.elbowN = s1.$1;
  j.handN = s1.$2;
  final s2 = solve(j.shoulderF, hf, Bones.upperArm, Bones.forearm, side(j.shoulderF, hf, -1));
  j.elbowF = s2.$1;
  j.handF = s2.$2;

  final s3 = solve(j.hipN, o(a.footN, b.footN), Bones.thigh, Bones.shin, 1);
  j.kneeN = s3.$1;
  j.footN = s3.$2;
  final s4 = solve(j.hipF, o(a.footF, b.footF), Bones.thigh, Bones.shin, front ? -1 : 1);
  j.kneeF = s4.$1;
  j.footF = s4.$2;
  if (a.kneeN != null || b.kneeN != null) {
    j.footN = o(a.footN, b.footN);
    j.kneeN = o(a.kneeN ?? _straight(a, true), b.kneeN ?? _straight(b, true));
  }
  if (a.kneeF != null || b.kneeF != null) {
    j.footF = o(a.footF, b.footF);
    j.kneeF = o(a.kneeF ?? _straight(a, false), b.kneeF ?? _straight(b, false));
  }
  if (!front) {
    // Khuỷu và gối không được lún xuống sàn khi nằm hay quỳ.
    Offset above(Offset p, double y) => p.dy < y ? Offset(p.dx, y) : p;
    j.elbowN = above(j.elbowN, .045);
    j.elbowF = above(j.elbowF, .045);
    j.kneeN = above(j.kneeN, .06);
    j.kneeF = above(j.kneeF, .06);
  }
  j.toeN = _mix(a.toeN, b.toeN, t);
  j.toeF = _mix(a.toeF ?? a.toeN, b.toeF ?? b.toeN, t);
  return j;
}

Offset _straight(Pose p, bool near) =>
    Offset.lerp(p.hip + Offset(near ? .09 : -.09, 0), near ? p.footN : p.footF, Bones.thigh / (Bones.thigh + Bones.shin))!;

/// Đồ vật đi kèm động tác.
enum Prop { none, mat, wall, chair, stool, step, dumbbells, box, desk, rope, counter }

/// Một chuyển động lặp: đi lần lượt qua các tư thế rồi quay về đầu.
class Move {
  const Move(this.poses, {this.beat = 1.1, this.front = false, this.swing = false, this.prop = Prop.none, this.smooth = true});
  final List<Pose> poses;

  /// Số giây cho mỗi đoạn giữa hai tư thế.
  final double beat;
  final bool front, swing, smooth;
  final Prop prop;

  double get seconds => poses.length < 2 ? beat : beat * poses.length;

  Joints at(double time) {
    if (poses.length < 2) return jointsOf(poses.first, poses.first, 0, front: front);
    final p = (time / beat) % poses.length;
    final i = p.floor();
    var t = p - i;
    if (smooth) t = t < .5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;
    return jointsOf(poses[i], poses[(i + 1) % poses.length], t, front: front, swing: swing);
  }
}
