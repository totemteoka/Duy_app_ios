import 'package:material_ui/material_ui.dart';

/// Mốc chuyển sang bố cục màn lớn (iPad, iPhone Duo mở, iPhone xoay ngang).
const double wideBreakpoint = 840;

bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= wideBreakpoint;

/// Hai cột cạnh nhau khi đủ rộng. Màn hẹp xếp dọc: left, right, leftBottom, rightBottom.
class TwoColumns extends StatelessWidget {
  const TwoColumns({
    super.key,
    required this.left,
    required this.right,
    this.leftBottom = const [],
    this.rightBottom = const [],
    this.rightOffset = 0,
    this.minWidth = 960,
    this.flexLeft = 3,
    this.flexRight = 2,
  });
  final List<Widget> left, right, leftBottom, rightBottom;
  final double minWidth;

  /// Khoảng đệm phía trên cột phải, chỉ khi hiện 2 cột.
  final double rightOffset;
  final int flexLeft, flexRight;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (c.maxWidth < minWidth) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...left, ...right, ...leftBottom, ...rightBottom],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: flexLeft,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...left, ...leftBottom]),
          ),
          const SizedBox(width: 20),
          Expanded(
            flex: flexRight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: rightOffset),
                ...right,
                ...rightBottom,
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// Đánh dấu chỗ tách sang cột phải trong [AdaptiveListView]; trên điện thoại không hiện gì.
class ColumnBreak extends StatelessWidget {
  const ColumnBreak({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Bề rộng tối đa của nội dung: rộng hơn trên iPad / iPhone Duo để chia 2 cột.
double adaptiveMaxWidth(BuildContext context) => isWide(context) ? 1280 : 720;

/// ListView tự chia 2 cột tại [ColumnBreak] khi màn đủ rộng (iPad, iPhone Duo, iPhone ngang).
class AdaptiveListView extends StatelessWidget {
  const AdaptiveListView({super.key, this.padding, required this.children});
  final EdgeInsetsGeometry? padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final cut = children.indexWhere((w) => w is ColumnBreak);
      if (cut < 0 || c.maxWidth < 1000) return ListView(padding: padding, children: children);
      return ListView(
        padding: padding,
        children: [
          TwoColumns(
            minWidth: 0,
            flexLeft: 1,
            flexRight: 1,
            left: children.sublist(0, cut),
            right: children.sublist(cut + 1),
          ),
        ],
      );
    },
  );
}
