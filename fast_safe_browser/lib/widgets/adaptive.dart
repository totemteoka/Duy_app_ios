import 'package:material_ui/material_ui.dart';

/// Màn hình rộng (iPad, màn trong của iPhone gập, điện thoại xoay ngang lớn).
bool isWideScreen(BuildContext context) => MediaQuery.sizeOf(context).width >= 700;

/// Scaffold cho các màn danh sách/cài đặt: trên màn rộng, nội dung được giữ ở giữa
/// với chiều rộng tối đa để dễ đọc (thanh tiêu đề vẫn kéo hết chiều ngang).
class WideScaffold extends StatelessWidget {
  const WideScaffold({super.key, this.appBar, required this.body, this.maxWidth = 820});

  final PreferredSizeWidget? appBar;
  final Widget body;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: appBar,
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: body,
          ),
        ),
      );
}
