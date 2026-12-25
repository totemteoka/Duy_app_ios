import 'package:material_ui/material_ui.dart';

/// Thói quen sinh hoạt đánh dấu mỗi ngày.
class Habit {
  const Habit(this.id, this.name, this.icon, this.why, this.how);
  final String id, name, why, how;
  final IconData icon;
}

const habits = [
  Habit('sleep', 'Slept 7 hours or more', Icons.bedtime_outlined, 'Sleep is when muscles repair and appetite settles. Adults need at least 7 hours.',
      'Set an alarm for going to bed, not only for getting up.'),
  Habit('walk', 'Walked 20 minutes', Icons.directions_walk, 'Easy walking counts toward the 150 minutes a week that health bodies recommend.',
      'Get off one stop early, or walk while you are on the phone.'),
  Habit('breaks', 'Took movement breaks', Icons.chair_alt_outlined, 'Long sitting stiffens hips, back and neck even if you train.',
      'Stand up for two minutes every hour. Turn on break reminders in Settings.'),
  Habit('light', 'Got morning daylight', Icons.wb_sunny_outlined, 'Bright light early helps your body clock, so you get sleepy on time.',
      'Drink your first coffee outside or by a window.'),
  Habit('screen', 'No screen 30 min before bed', Icons.phonelink_erase, 'Bright screens and endless feeds keep the brain awake.',
      'Charge your phone outside the bedroom.'),
  Habit('veg', 'Ate 5 fruit and vegetables', Icons.eco_outlined, 'WHO recommends at least 400 g, or five portions, of fruit and vegetables a day.',
      'Put vegetables on the plate first. Frozen ones count.'),
  Habit('stretch', 'Stretched for 5 minutes', Icons.self_improvement, 'Short, regular stretching keeps everyday movement comfortable.',
      'Tie it to something you already do, like waiting for the kettle.'),
  Habit('people', 'Time with someone I love', Icons.favorite_border, 'Close relationships are linked to a longer, healthier life.',
      'Ten minutes, no phone, one real question.'),
];

/// Thử thách nhỏ mỗi ngày, làm xong trong vài phút.
const dailyDares = [
  'Hold a plank for as long as you can keep good form',
  'Stand up from a chair 15 times without your hands',
  'Balance on each leg for 30 seconds while you brush your teeth',
  'Take the stairs every time today',
  'Walk for 10 minutes after your biggest meal',
  'Do 20 slow squats before lunch',
  'Eat one vegetable you have not had this week',
  'Dance to one whole song',
  'Sit against a wall for 45 seconds',
  'Put your phone away for one whole meal',
  'Do 10 push-ups, on any height you like',
  'Drink only water, tea or coffee today',
  'Stretch your hips for one minute each side',
  'Invite someone for a walk',
  'Go to bed 30 minutes earlier tonight',
  'Carry your shopping home with perfect posture',
  'Do 30 calf raises while something is cooking',
  'Breathe slowly for five minutes',
  'Tidy one room at full speed',
  'Say thank you to your body for one thing it did today',
  'Do 10 bird dogs on each side',
];

/// Mẹo theo ngày, xoay vòng.
const dailyTips = [
  'If you can talk but not sing, you are at a good moderate pace.',
  'Two short workouts beat one long one that never happens.',
  'Muscle soreness that fades in 1 to 3 days is normal. Sharp or joint pain is not.',
  'Film one set from the side. Your eyes catch what your body does not feel.',
  'Fill half your plate with vegetables first, then add the rest.',
  'Beans, tofu, eggs and canned fish are the cheapest protein around.',
  'Walk for ten minutes after a big meal. Your blood sugar will thank you.',
  'Warm up with the same move you are about to do, only lighter.',
  'A rest day is part of the plan. Muscles grow while you recover.',
  'Pain in the chest, fainting or strong breathlessness means stop and get medical help.',
  'Add weight only when you can do every rep with good form.',
  'Stiff neck? Raise your screen before you stretch.',
  'Drink a glass of water before you decide you are hungry.',
  'Balance matters at any age. Brush your teeth standing on one leg.',
  'Breathe out on the hard part of every lift.',
  'Planning a hard day at work? Train the evening before, not the same night.',
  'Carry shopping in both hands. It is a workout with a purpose.',
  'Good shoes for standing jobs are training gear, too.',
  'Holding your breath raises the pressure in your body. Keep the air moving.',
  'Your last rep should look like your first.',
  'Grip a little looser. Tight hands make tight shoulders.',
  'Plan rest days in your calendar like you plan training days.',
  'A warm-up can be the first five minutes of the workout, done slowly.',
  'Sleep is free, legal and makes you stronger.',
  'Stairs are the cheapest gym in town.',
  'If a stretch makes you hold your breath, ease off.',
  'Strong calves help you stand all day.',
  'Ask your partner for a walk before you ask for a talk.',
  'Hunger that comes suddenly and wants only one food is often boredom or stress.',
  'Keep a bottle of water where you work.',
  'Eat slowly. Fullness takes a while to arrive.',
  'Any movement counts. Cleaning, gardening and dancing are on the list.',
  'Do the thing you like. The best sport is the one you keep doing.',
  'Compare yourself with last month, not with a stranger online.',
  'Two strength days a week are enough to feel a real change.',
  'When life is too full, do five minutes. Keep the habit, not the record.',
  'New pain in training? Go lighter, slower, or shorter before you stop completely.',
  'Look up from your screen and focus on something far away now and then.',
  'Kind words after a hard day are recovery, too.',
  'Coming back after illness? Start with half of what you did before.',
];
