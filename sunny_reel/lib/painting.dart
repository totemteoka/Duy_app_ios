import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'challenge_card.dart';
import 'film.dart';
import 'look.dart';
import 'pro/paywall_screen.dart';
import 'pro/premium_service.dart';
import 'reel_store.dart';
import 'style.dart';
import 'week_store.dart';

const outOfPaint = 'You have used your ${WeekStore.freePaintings} free paintings this week. New ones arrive on Monday.';

/// Vẽ một ảnh thành tranh và cất vào cuộn băng, ảnh gốc giữ nguyên. [whole] để giữ trọn khung ảnh từ album.
Future<Shot?> paintIt(BuildContext context, ReelStore reel, String from, {bool whole = false}) async {
  final week = context.read<WeekStore>(), pro = context.read<PremiumService>().isPremium;
  if (!week.usePainting(pro: pro)) {
    await openPaywall(context, reason: outOfPaint);
    return null;
  }
  try {
    final shot = await reel.add('jpg', (to) => Film.photo(from, to, Look.plain, null, fit: whole, paint: true));
    if (context.mounted) await countShot(context, shot, ShotKind.painting);
    return shot;
  } catch (e) {
    debugPrint('Paint: $e');
    week.givePaintingBack(pro: pro);
    if (context.mounted) toast(context, 'This picture could not be painted.');
    return null;
  }
}
