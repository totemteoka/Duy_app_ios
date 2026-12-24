import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'engine/photo.dart';
import 'screens/home_screen.dart';
import 'services/premium_service.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  // Chỉ chạy màn hình dọc (khóa thêm trong Info.plist và AndroidManifest.xml).
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  clearTemp();
  final premium = PremiumService()..init(); // không chờ: mạng chậm không làm treo màn hình mở app
  runApp(ChangeNotifierProvider.value(value: premium, child: const BlurPicApp()));
}

class BlurPicApp extends StatelessWidget {
  const BlurPicApp({super.key, this.home = const HomeScreen()});
  final Widget home;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Blur Pic Censor',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: home,
      );
}
