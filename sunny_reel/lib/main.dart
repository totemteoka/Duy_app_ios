import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'camera_screen.dart';
import 'film.dart';
import 'outfit.dart';
import 'pro/premium_service.dart';
import 'reel_store.dart';
import 'style.dart';
import 'week_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Film.holdTurn(false);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final reel = ReelStore(Directory('${(await getApplicationSupportDirectory()).path}/reel'));
  await reel.load();
  final outfit = Outfit(), week = WeekStore(), pro = PremiumService();
  await outfit.load();
  await week.load();
  // Hỏi cửa hàng ở phía sau, không bắt người dùng chờ mới mở được camera.
  pro.init();
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: outfit),
      ChangeNotifierProvider.value(value: week),
      ChangeNotifierProvider.value(value: pro),
    ],
    child: MaterialApp(title: 'Sunny Reel', debugShowCheckedModeBanner: false, theme: buildTheme(), home: CameraScreen(reel: reel)),
  ));
}
