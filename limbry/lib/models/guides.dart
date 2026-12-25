import 'package:material_ui/material_ui.dart';

enum Topic {
  train('Training', Icons.fitness_center), food('Food', Icons.restaurant_outlined), mind('Sleep & mind', Icons.bedtime_outlined),
  work('Work', Icons.work_outline), care('Aches & injuries', Icons.healing_outlined), love('Body & love', Icons.favorite_border), life('Stages of life', Icons.diversity_1_outlined);

  const Topic(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Một bài kiến thức ngắn. Mỗi bài đều có nguồn y tế mở được ngay trong app.
class Guide {
  const Guide(this.id, this.topic, this.title, this.intro, this.parts, this.source, {this.moves = const [], this.doctor, this.adult = false});
  final String id, title, intro;
  final Topic topic;
  final List<(String, List<String>)> parts;
  final (String, String) source;

  /// Động tác nên thử sau khi đọc.
  final List<String> moves;

  /// Dấu hiệu cần đi khám.
  final String? doctor;

  /// Chuyện đời sống vợ chồng: ẩn với người dưới 18 tuổi.
  final bool adult;
}

const _nhs = 'https://www.nhs.uk/', _who = 'https://www.who.int/news-room/fact-sheets/detail/';
const _activity = ('Physical activity, World Health Organization', '${_who}physical-activity');
const _diet = ('Healthy diet, World Health Organization', '${_who}healthy-diet');
const _drinks = ('Water, drinks and hydration, NHS', '${_nhs}live-well/eat-well/food-guidelines-and-food-labels/water-drinks-nutrition/');
const _stretch = ('How to stretch after exercising, NHS', '${_nhs}live-well/exercise/how-to-stretch-after-exercising/');
const _back = ('Back pain, NHS', '${_nhs}conditions/back-pain/');
const _sprain = ('Sprains and strains, NHS', '${_nhs}conditions/sprains-and-strains/');
const _breath = ('Breathing exercises for stress, NHS', '${_nhs}mental-health/self-help/guides-tools-and-activities/breathing-exercises-for-stress/');
const _sleep = ('About sleep, CDC', 'https://www.cdc.gov/sleep/about/index.html');
const _protein = ('Protein and exercise, International Society of Sports Nutrition', 'https://pubmed.ncbi.nlm.nih.gov/28642676/');
const _heart = ('Target heart rates, American Heart Association', 'https://www.heart.org/en/healthy-living/exercise-and-physical-activity/fitness-basics/target-heart-rates');

const guides = [
  Guide('effort', Topic.train, 'How hard should it feel?', 'You do not need a watch. Your voice is a good meter.', [
    ('The talk test', ['Easy: you can sing.', 'Moderate: you can talk, but not sing.', 'Hard: only a few words before you need air.']),
    ('How much in a week', ['150 minutes of moderate movement, or 75 minutes of hard movement, or a mix.', 'Add muscle work on two days.', 'Short blocks count. Ten minutes is a real session.']),
    ('A simple mix', ['Keep most days easy or moderate.', 'Add one or two hard days once you feel ready.', 'Hard today means easy tomorrow.']),
  ], _activity, moves: ['march', 'run', 'jack'], doctor: 'Stop and get help at once for chest pain, fainting or unusual breathlessness.'),
  Guide('warmup', Topic.train, 'Warm up, cool down', 'Five minutes at each end make training feel better.', [
    ('Before', ['Start with two minutes of marching.', 'Do a small, slow version of the moves you are about to train.', 'Finish with a few faster ones.']),
    ('After', ['Walk until you breathe calmly again.', 'Hold each stretch for 15 to 20 seconds.', 'Pull gently and never bounce.']),
  ], _stretch, moves: ['march', 'quad', 'hamstring', 'kneehug']),
  Guide('progress', Topic.train, 'Getting stronger', 'Muscles adapt to what you ask of them, a little more each time.', [
    ('Three ways to do more', ['One or two more reps with the same good form.', 'A slower way down.', 'A harder version or a little more weight.']),
    ('The set is done when', ['You need a short rest before you could repeat it.', 'Your form starts to change.', 'You could do maybe two more good ones.']),
    ('Be patient', ['The first weeks are your nerves learning the move.', 'Visible change takes months, so take a photo or note today.', 'A week off does not erase your work.']),
  ], _activity, moves: ['squat', 'incline', 'row']),
  Guide('heart', Topic.train, 'Your heart rate', 'Numbers help some people. They are averages, so use them as a rough guide.', [
    ('Resting pulse', ['Measure it in the morning before coffee.', 'Between 60 and 100 beats is normal for most adults.', 'Active people are often lower.']),
    ('While you train', ['Highest rate is about 220 minus your age.', 'Moderate is about 50 to 70 percent of that.', 'Hard is about 70 to 85 percent of that.']),
    ('Good to know', ['Some heart medicines slow your pulse. Go by the talk test and ask your doctor.', 'Heat, stress and poor sleep raise it.']),
  ], _heart, moves: ['march', 'knees']),
  Guide('stuck', Topic.train, 'When you do not feel like it', 'Everybody has these days. Coaches, too.', [
    ('Make it tiny', ['Put on your shoes and do five minutes.', 'You may stop after that. Often you will not want to.']),
    ('Make it easy', ['Lay out your clothes the night before.', 'Train at the same time and place.', 'Ask a friend to join you on one day.']),
    ('Make it kind', ['Missing one day is life. Start again with the next one.', 'Choose a sport you would do for fun.', 'If nothing brings you joy for two weeks, talk to a doctor. That is not laziness.']),
  ], _activity),

  Guide('plate', Topic.food, 'A plate that works', 'No forbidden food, no counting. Just look at your plate.', [
    ('Build it', ['Half vegetables and fruit.', 'A quarter wholegrains or potatoes.', 'A quarter beans, fish, eggs, tofu or lean meat.']),
    ('Every day', ['Five portions of fruit and vegetables, about 400 g.', 'Beans, nuts and wholegrains most days.', 'Sweet drinks and sweets as a treat, not a habit.']),
  ], _diet),
  Guide('proteins', Topic.food, 'Protein without the hype', 'Useful for muscles, easy to get from normal food.', [
    ('How much', ['People who train do well with about 1.4 to 2 g for each kilo of body weight a day.', 'Spread it over your meals.']),
    ('Cheap sources', ['Eggs, beans, lentils and tofu.', 'Canned fish, chicken thighs, plain yogurt.', 'Powder is practical, never necessary.']),
  ], _protein, doctor: 'With kidney disease, ask your doctor before you eat more protein.'),
  Guide('around', Topic.food, 'Eating around training', 'Timing matters less than people say. Comfort matters more.', [
    ('Before', ['A normal meal two to three hours earlier, or a small snack one hour earlier.', 'Banana, toast or yogurt sit well for most people.']),
    ('After', ['Your next meal is usually early enough.', 'Mix protein, grains and vegetables.', 'Drink to thirst, more on hot days.']),
  ], _protein),
  Guide('drinks', Topic.food, 'What to drink', 'Pale yellow is the colour you are looking for.', [
    ('Enough', ['Six to eight cups of fluid suit most people.', 'More in heat, in long training, when ill, pregnant or breastfeeding.', 'Tea, coffee and low-fat milk count, too.']),
    ('Go easy on', ['Sugary drinks.', 'More than one small glass of juice, 150 ml, a day.', 'Late coffee, if you sleep badly.']),
  ], _drinks),
  Guide('salt', Topic.food, 'Less salt, same taste', 'Most of it hides in sauces, bread, noodles and snacks.', [
    ('The target', ['Less than 5 g of salt a day, just under a teaspoon.', 'That is under 2 g of sodium on a label.']),
    ('Small moves', ['Taste before you add fish or soy sauce.', 'Use lime, garlic, chili, vinegar and herbs.', 'Leave some of the broth in the bowl.', 'Compare two labels and take the lower one.']),
  ], ('Sodium reduction, World Health Organization', '${_who}sodium-reduction'), doctor: 'Potassium salt is not safe for everyone, for example with kidney disease. Ask first.'),
  Guide('party', Topic.food, 'Parties and holidays', 'New Year, weddings, birthdays. Enjoy them.', [
    ('At the table', ['Take a small plate and try what you really love.', 'Start with vegetables and protein.', 'Talk more, chew slower.']),
    ('With drinks', ['A glass of water between two alcoholic drinks.', 'Less is better for health, and none is fine.', 'Never drive after drinking.']),
    ('The day after', ['Normal breakfast, a walk, an early night.', 'No punishment workouts. One evening changes nothing.']),
  ], ('Alcohol units, NHS', '${_nhs}live-well/alcohol-advice/calculating-alcohol-units/')),
  Guide('peace', Topic.food, 'At peace with food', 'Healthy eating should make life bigger, not smaller.', [
    ('Good signs', ['You eat with other people.', 'You can enjoy cake without paying for it in the gym.', 'You think about other things most of the day.']),
    ('Warning signs', ['Skipping meals to make up for eating.', 'Being sick on purpose, or training through injury to burn food off.', 'Fear, secrets or shame around eating.']),
  ], ('Eating disorders, NHS', '${_nhs}mental-health/feelings-symptoms-behaviours/behaviours/eating-disorders/overview/'), doctor: 'If the warning signs sound familiar, please tell someone you trust and a doctor. Eating problems are treatable at any weight.'),

  Guide('sleeping', Topic.mind, 'Sleep better tonight', 'The strongest legal performance booster there is.', [
    ('How much', ['Adults: 7 hours or more.', 'Teenagers: 8 to 10 hours.']),
    ('In the evening', ['Same bedtime every day, also at weekends.', 'Cool, dark and quiet room.', 'Screens off 30 minutes before bed.', 'No big meal or alcohol right before sleep.']),
    ('In the daytime', ['Daylight soon after waking up.', 'Move your body.', 'No coffee in the afternoon or evening.']),
  ], _sleep, moves: ['child', 'kneehug'], doctor: 'Loud snoring with pauses in breathing, or tiredness that never leaves, needs a check.'),
  Guide('stress', Topic.mind, 'Five minutes against stress', 'Your breath is the brake pedal you always carry with you.', [
    ('How to', ['Sit or lie so that your back is supported.', 'Breathe in through your nose, down into your belly, and count to five.', 'Breathe out through your mouth and count to five.', 'Go on for five minutes. Do it daily and it works better.']),
    ('Other quick brakes', ['A brisk ten-minute walk.', 'Cold water on your face.', 'Writing down the three things that matter tomorrow.']),
  ], _breath, doctor: 'If worry or sadness fills most days, help exists and it works. Ask a doctor, or call your local crisis line if you are in danger.'),
  Guide('mood', Topic.mind, 'Moving for your mood', 'Regular movement helps with symptoms of anxiety and depression.', [
    ('What works', ['The kind you will repeat.', 'Outside, if you can.', 'With people, if you like people.']),
    ('On dark days', ['Set the bar at one song or one block.', 'Tell one person how you are.', 'Exercise helps. It does not replace treatment.']),
  ], _activity, moves: ['march', 'sidebend']),

  Guide('deskset', Topic.work, 'Set up your desk', 'Ten minutes once, comfort for years.', [
    ('Chair', ['Feet flat on the floor or on a box.', 'Knees about level with your hips.', 'Lower back touching the backrest.']),
    ('Screen and hands', ['Top of the screen near eye level, an arm away.', 'Elbows close to your body, wrists straight.', 'With a laptop: a stand plus a separate keyboard.']),
    ('Most important', ['Your best posture is the next one. Change it often.', 'Stand up for two minutes every hour.']),
  ], ('Good posture at a screen, HSE', 'https://www.hse.gov.uk/msd/dse/good-posture.htm'), moves: ['desk', 'chintuck', 'chest']),
  Guide('standing', Topic.work, 'Standing all day', 'Shops, kitchens, salons, classrooms, factories.', [
    ('At work', ['Shift your weight and put one foot on a low step now and then.', 'Keep your knees soft.', 'Sit down in your break and lift your feet.']),
    ('At home', ['Calf raises and calf stretches.', 'Two pairs of good shoes, worn in turn.', 'Ten minutes with your feet up on a pillow.']),
  ], _back, moves: ['calf', 'hamstring', 'bridge'], doctor: 'One swollen, warm, painful calf needs a doctor the same day.'),
  Guide('shift', Topic.work, 'Night and shift work', 'Your body clock is stubborn. Work with it.', [
    ('Around a night shift', ['Take a nap before you start.', 'Bright light early in the shift, less toward the end.', 'Eat your main meal before, and small snacks at night.']),
    ('Sleeping by day', ['Dark curtains, earplugs, phone on silent.', 'Tell your family your sleeping hours.', 'Train after you wake up, not before bed.']),
  ], _sleep, doctor: 'Never drive home fighting sleep. Take a nap, a taxi or a bus.'),
  Guide('heavy', Topic.work, 'Lifting for a living', 'Your back likes movement and dislikes surprises.', [
    ('Before the lift', ['Test the weight with one corner.', 'Clear your path.', 'Ask for help or a trolley. That is skill, not weakness.']),
    ('During', ['Load close, legs bent, back long.', 'Turn with your feet.', 'Breathe out on the hard part.']),
    ('After work', ['A short walk before you sit down.', 'Train legs, back and core twice a week.']),
  ], ('Good handling technique, HSE', 'https://www.hse.gov.uk/msd/manual-handling/good-handling-technique.htm'), moves: ['liftbox', 'hinge', 'carry']),

  Guide('backpain', Topic.care, 'My back hurts', 'Very common, and it often gets better within a few weeks.', [
    ('Do', ['Stay active and keep up your day as well as you can.', 'Try gentle back stretches, walking or swimming.', 'Cold or warmth, wrapped in a towel, whichever feels better.']),
    ('Do not', ['Stay in bed for long.', 'Push into sharp pain.']),
  ], _back, moves: ['catcow', 'kneehug', 'birddog'],
      doctor: 'Go to emergency care if back pain comes with numbness around the genitals or bottom, trouble peeing or holding stool, weakness in both legs, chest pain, or after a serious accident. See a doctor soon if you have a fever, or if it gets worse or lasts weeks.'),
  Guide('sprainaid', Topic.care, 'Twisted or pulled something?', 'The first days are about calm. After that, movement heals.', [
    ('First two days', ['Protect it and rest.', 'Ice wrapped in a cloth, up to 20 minutes every two to three hours.', 'A bandage during the day, and keep it raised.', 'No heat, alcohol or massage yet.']),
    ('Then', ['Move it as soon as pain allows.', 'Most sprains feel better after two weeks.', 'Wait up to eight weeks before running or jumping.']),
  ], _sprain, doctor: 'Go to emergency care if you heard a crack, the shape has changed, it is numb or pale, or you cannot put weight on it.'),
  Guide('sore', Topic.care, 'Sore or injured?', 'One is a sign of training. The other is a sign to stop.', [
    ('Normal soreness', ['Dull, on both sides, in the muscle.', 'Starts the next day and fades within three days.', 'Feels better when you move gently.']),
    ('Not normal', ['Sharp, in one spot or inside a joint.', 'Starts during a move.', 'Swelling, bruising or a joint that gives way.']),
  ], _sprain, moves: ['march', 'child'], doctor: 'Very strong muscle pain with dark urine after hard training is an emergency.'),
  Guide('ill', Topic.care, 'Training when ill', 'Fitness waits. It does not run away in a week.', [
    ('Stay home and rest', ['With a fever, aching body, chest cough or stomach bug.', 'When your pulse is much higher than usual.']),
    ('Coming back', ['Wait until you feel normal in daily life.', 'Start with half your usual time.', 'Add a little every second day.']),
  ], _activity, doctor: 'Chest pain, a racing heart or breathlessness after an infection needs a check before you train again.'),
  Guide('hot', Topic.care, 'Training in the heat', 'Summer sessions need a different plan.', [
    ('Plan', ['Early morning or evening, in the shade.', 'Light clothes, a hat, water with you.', 'Slower and shorter for the first one or two weeks.']),
    ('Stop when', ['You feel dizzy, sick, get a headache or cramps.', 'Go to the shade, drink, cool your neck and arms.']),
  ], ('Heat exhaustion and heatstroke, NHS', '${_nhs}conditions/heat-exhaustion-heatstroke/'), doctor: 'Confusion, fainting or very hot skin can be heatstroke. Call an ambulance and cool the person down right away.'),

  Guide('stamina', Topic.love, 'Fitness and intimacy', 'A fitter body makes closeness easier. It is not a competition.', [
    ('What training changes', ['Better circulation and stamina.', 'More comfortable hips and back.', 'Better mood, sleep and body image.']),
    ('What matters more', ['Feeling safe with each other.', 'Time without phones.', 'Saying what you like, and asking the other person.']),
  ], _activity, moves: ['bridge', 'hipflexor', 'pelvic'], adult: true),
  Guide('erection', Topic.love, 'Erection problems', 'Most men know this now and then. Stress, tiredness and alcohol are common reasons.', [
    ('What can help', ['Daily movement and a healthy weight.', 'No smoking, less alcohol.', 'Less stress, more sleep.', 'Talking with your partner without blame.']),
    ('Be careful', ['Pills bought online are often fake and can be dangerous, especially with heart medicine.', 'Many hours of cycling a week can make it worse. Take a break from it.']),
  ], ('Erectile dysfunction, NHS', '${_nhs}conditions/erection-problems-erectile-dysfunction/'), adult: true, moves: ['pelvic', 'march'],
      doctor: 'If it keeps happening, see a doctor. It can be the first sign of heart disease or diabetes, and it can be treated.'),
  Guide('leaks', Topic.love, 'Leaks when you laugh or jump', 'Millions of people have this. It is common, and it is treatable.', [
    ('What to do', ['Practise your pelvic floor every day. Squeeze and lift, then let go completely.', 'Tighten it just before you cough, lift or jump.', 'Swap jumps for marching while you build strength.']),
    ('What not to do', ['Drink much less. Strong urine irritates the bladder.', 'Go to the toilet just in case all day long.']),
  ], ('Urinary incontinence, NHS', '${_nhs}conditions/urinary-incontinence/'), moves: ['pelvic', 'bridge', 'march'], doctor: 'Tell a doctor about any kind of leak. A pelvic floor physiotherapist can check whether you do the exercise right.'),
  Guide('talk', Topic.love, 'Talking about closeness', 'The best couples are not mind readers. They ask.', [
    ('Try saying', ['"I like it when you..."', '"Can we slow down?"', '"Not today, but I would love to sit close."']),
    ('Always true', ['Yes only counts when it is free, awake and sober enough.', 'Anyone may change their mind at any time.', 'A no is about this moment, not about your worth.']),
    ('When it hurts', ['Stop. Pain is never part of the deal.', 'Take more time, talk, and get it checked if it returns.']),
  ], ('Sexual health, World Health Organization', 'https://www.who.int/health-topics/sexual-health'), adult: true, doctor: 'If you ever feel pressured, afraid or hurt by a partner, that is not your fault. A doctor or a local helpline can help you safely.'),
  Guide('together', Topic.love, 'Fit as a couple', 'Moving together gives you something to talk about besides chores.', [
    ('Easy starts', ['A walk after dinner, twice a week.', 'One sport that is new for both of you.', 'Cook one new dish every Sunday.']),
    ('Keep it nice', ['Cheer, do not coach, unless you are asked.', 'Different pace is fine. Meet at the end.', 'Never comment on the other one\'s body to motivate them.']),
  ], _activity, moves: ['squat', 'jab', 'plank']),
  Guide('period', Topic.love, 'Training and your period', 'You can train on any day of your cycle, if you feel like it.', [
    ('Ideas', ['Gentle movement can ease cramps for some people.', 'Go by your energy, not by an app calendar.', 'A dark, comfortable outfit takes away one worry.']),
    ('Watch out', ['Training a lot and eating little can stop your periods. That harms your bones.']),
  ], ('Missed or late periods, NHS', '${_nhs}symptoms/missed-or-late-periods/'), moves: ['catcow', 'child', 'march'], doctor: 'See a doctor if your periods stop for three months, or if pain or bleeding keeps you from living your life.'),

  Guide('teens', Topic.life, 'Teenagers', 'Try many sports. Your body is still under construction.', [
    ('How much', ['Aim for 60 minutes of movement a day, on average.', 'Mix sport, play and muscle work.', 'Break up long hours of sitting.']),
    ('Smart and safe', ['Learn weights with a qualified adult who watches you.', 'No diets, no fat burners, no muscle pills.', 'Eat breakfast and sleep 8 to 10 hours.']),
  ], ('Activity for children and young people, NHS', '${_nhs}live-well/exercise/physical-activity-guidelines-children-and-young-people/'), moves: ['squat', 'incline', 'rope']),
  Guide('pregnant', Topic.life, 'Pregnancy', 'Moving is good for you and safe for your baby in a healthy pregnancy.', [
    ('Do', ['Aim for 150 moderate minutes a week. Start with 10 a day if you are new.', 'Walking, swimming and gentle strength are good choices.', 'Practise your pelvic floor daily.', 'Drink, stay cool and eat something first.']),
    ('Avoid', ['Sports with a risk of falling or bumps to your belly.', 'Lying flat on your back for more than a few minutes later in pregnancy.', 'Starting a new, hard sport now.', 'Scuba diving.']),
  ], ('Exercise in pregnancy, NHS', '${_nhs}pregnancy/keeping-well/exercise/'), moves: ['march', 'catcow', 'pelvic', 'sideleg'],
      doctor: 'Ask your midwife or doctor before you start. Stop and call them if you bleed, leak fluid, feel dizzy, or have chest pain or contractions.'),
  Guide('older', Topic.life, 'Over 65', 'It is never too late. Strength and balance come back at any age.', [
    ('Every week', ['Something light every day, even just standing up more often.', 'Strength, balance and flexibility on at least two days.', '150 moderate minutes if you can. Less is still good.']),
    ('Prevent falls', ['Practise standing on one leg beside a wall.', 'Good light, no loose rugs, shoes with grip.', 'Have your eyes and medicines checked once a year.']),
  ], ('Activity for older adults, NHS', '${_nhs}live-well/exercise/physical-activity-guidelines-older-adults/'), moves: ['sitstand', 'tree', 'march'], doctor: 'Tell your doctor about any fall, even if you were not hurt.'),
  Guide('bigger', Topic.life, 'Starting in a bigger body', 'You belong in every park, pool and gym.', [
    ('Kind choices', ['Walking, cycling and water take load off your joints.', 'Hands on a wall or table make push-ups friendly.', 'Two strength days protect muscle if you also lose weight.']),
    ('Good goals', ['Stairs without a break.', 'Sleep, mood and blood pressure.', 'Half a kilo a week is plenty, if you want to lose weight.']),
  ], _activity, moves: ['march', 'sitstand', 'incline']),
  Guide('return', Topic.life, 'Back after a long break', 'Your body remembers more than you think.', [
    ('First month', ['Start with half of what you used to do.', 'Leave a day between sessions.', 'Add time first, then speed, then weight.']),
    ('Head games', ['Do not compare with the old you.', 'Write down every session. They add up.']),
  ], _activity, moves: ['march', 'squat', 'birddog'], doctor: 'Get a check first if you have heart disease, diabetes or high blood pressure, or if you feel chest pain when you move.'),

  Guide('muscledays', Topic.train, 'Why two muscle days', 'Walking is great. Your muscles still ask for something more.', [
    ('What counts', ['Moves where you need a short rest before you can repeat them.', 'Body weight, bands, bottles, heavy gardening or carrying shopping.', 'All major groups: legs, hips, back, belly, chest, shoulders and arms.']),
    ('How to spread it', ['Two days a week or more for each group.', 'Leave a day between hard sessions for the same muscles.', 'Ten minutes on four days works as well as one long session.']),
    ('What you get', ['Easier stairs, bags and floors.', 'Stronger bones and steadier joints.', 'A body map that stays bright.']),
  ], ('How to improve your strength and flexibility, NHS', '${_nhs}live-well/exercise/how-to-improve-strength-flexibility/'), moves: ['squat', 'counter', 'row', 'bridge']),
  Guide('fibre', Topic.food, 'Fibre, the quiet helper', 'Most people eat too little of it. Your bowel, heart and appetite notice.', [
    ('How much', ['Adults do well with about 30 g a day.', 'Add it slowly and drink more, or your belly will complain.']),
    ('Easy swaps', ['Wholegrain bread, oats and brown rice.', 'Beans or lentils in soup, curry or sauce.', 'Potatoes with their skin.', 'Fruit, nuts or vegetable sticks as a snack.']),
    ('A day that gets close', ['Oats with a banana.', 'Bean salad and wholegrain bread.', 'Two vegetables with dinner, fruit after it.']),
  ], ('How to get more fibre into your diet, NHS', '${_nhs}live-well/eat-well/digestive-health/how-to-get-more-fibre-into-your-diet/')),
  Guide('fats', Topic.food, 'Good fat, less good fat', 'Fat is not the enemy. The kind and the amount matter.', [
    ('More often', ['Olive, rapeseed and sunflower oil.', 'Nuts, seeds and avocado.', 'Oily fish once a week.']),
    ('Less often', ['Butter, lard, coconut and palm oil.', 'Fatty meat, sausages and pastry.', 'Deep-fried food.']),
    ('In the kitchen', ['Measure oil with a spoon.', 'Grill, bake or steam.', 'Take the skin off chicken.']),
  ], ('Different types of fat, NHS', '${_nhs}live-well/eat-well/food-types/different-fats-nutrition/')),
  Guide('vitd', Topic.food, 'Vitamin D and the sun', 'Your skin makes it from sunlight. In dark months that is harder.', [
    ('What it does', ['Helps keep bones, teeth and muscles healthy.', 'Food alone gives only a little: oily fish, egg yolk, fortified foods.']),
    ('Who should think about a supplement', ['People in places with little sun in autumn and winter.', 'People who are mostly indoors or cover most of their skin.', 'People with dark skin who live far from the equator.']),
    ('Not too much', ['10 micrograms a day is enough for most people.', 'Never more than 100 micrograms a day unless a doctor says so.', 'You cannot get too much from the sun, but you can burn. Cover up in time.']),
  ], ('Vitamin D, NHS', '${_nhs}conditions/vitamins-and-minerals/vitamin-d/'), doctor: 'Ask a doctor or pharmacist first if you have kidney problems or take regular medicine.'),
  Guide('iron', Topic.food, 'Tired? Think of iron', 'Low iron is common, especially with heavy periods. It can be tested and treated.', [
    ('Possible signs', ['Tired and out of energy.', 'Short of breath on easy stairs.', 'Paler skin than usual, a pounding heart.']),
    ('Iron on your plate', ['Dark green leaves, beans and lentils.', 'Meat, and cereals or bread with extra iron.', 'Dried apricots, prunes and raisins.']),
    ('Good to know', ['Large amounts of tea and coffee make it harder to take in iron.', 'Do not start high-dose tablets without a test.']),
  ], ('Iron deficiency anaemia, NHS', '${_nhs}conditions/iron-deficiency-anaemia/'), doctor: 'See a doctor for a blood test if you notice these signs. In men and after menopause the cause should always be checked.'),
  Guide('gut', Topic.food, 'A happier bowel', 'Nobody talks about it, everybody knows it.', [
    ('Eat and drink', ['More fibre, step by step.', 'Plenty of water and less alcohol.', 'Fruit, oats and seeds.']),
    ('On the toilet', ['Same time each day, without rushing.', 'Rest your feet on a low stool so your knees are above your hips.', 'Do not hold it in when you feel the urge.']),
    ('Move', ['A daily walk or run helps things along.', 'Belly breathing relaxes the muscles down there.']),
  ], ('Constipation, NHS', '${_nhs}conditions/constipation/'), moves: ['march', 'kneehug', 'squat'], doctor: 'See a doctor if it does not improve, or if you see blood, lose weight without trying, or feel tired all the time.'),
  Guide('lonely', Topic.mind, 'When you feel alone', 'Loneliness is a signal like hunger. It says you need people, not that something is wrong with you.', [
    ('Small first steps', ['Write to one person today and ask one real question.', 'Say a few words to a neighbour or at the shop.', 'Put a regular call into your calendar.']),
    ('Meet people while doing something', ['A sports group, a choir, a course or helping out.', 'Go three times before you judge it.', 'Moving side by side makes talking easier.']),
    ('Be fair to yourself', ['Other people show their best moments online.', 'You can feel lonely in a crowd or a relationship, too.']),
  ], ('Loneliness, Every Mind Matters, NHS', '${_nhs}every-mind-matters/lifes-challenges/loneliness/'), doctor: 'If you feel hopeless or think about hurting yourself, call your local emergency number or a crisis line now. You deserve help today.'),
  Guide('pressure', Topic.care, 'Know your blood pressure', 'High blood pressure usually has no symptoms. Measuring is the only way to know.', [
    ('The numbers', ['Between 90/60 and 120/80 is ideal for most adults.', '140/90 or more on two different days counts as high.', 'One high value after stress or coffee is not a diagnosis.']),
    ('Measure it well', ['Sit quietly for five minutes first.', 'Feet flat, back supported, arm at heart height.', 'Do not talk while you measure.']),
    ('What brings it down', ['Less salt, more fruit and vegetables.', 'Moving regularly.', 'Less alcohol and no tobacco.', 'Your medicine, every day, if you were given one.']),
  ], ('Hypertension, World Health Organization', '${_who}hypertension'), moves: ['march', 'squat'], doctor: 'Call emergency services for a very high value with severe headache, chest pain, confusion or trouble seeing. Never stop your medicine on your own.'),
  Guide('smoke', Topic.care, 'Leaving cigarettes behind', 'It is one of the best things you can do for your body, at any age.', [
    ('What happens', ['After two days your sense of taste and smell gets better.', 'After three days breathing feels easier.', 'After one year your risk of a heart attack has halved compared with a smoker.']),
    ('Prepare', ['Choose a date and tell people.', 'Throw away ashtrays and lighters.', 'Write down your three strongest reasons.']),
    ('When the urge comes', ['It passes within minutes. Walk, drink water, breathe slowly.', 'Patches, gum and medicine help. Support from a person helps even more.', 'A slip is not the end. Go on with the next hour.']),
  ], ('Quit smoking, NHS', '${_nhs}better-health/quit-smoking/'), moves: ['march', 'jab']),
  Guide('bones', Topic.life, 'Strong bones for later', 'Bones answer to load, just like muscles. You can start at any age.', [
    ('Load them', ['Walking, stairs, dancing and easy jumps if your joints like them.', 'Strength work two days a week.', 'Balance work, so you do not fall.']),
    ('Feed them', ['Calcium from milk, yogurt, tofu with calcium, leafy greens or small fish with bones.', 'Enough vitamin D.', 'Enough food. Strict dieting weakens bones.']),
    ('Protect them', ['No smoking and little alcohol.', 'Good light and no loose rugs at home.']),
  ], ('Osteoporosis, NHS', '${_nhs}conditions/osteoporosis/'), moves: ['squat', 'calf', 'tree', 'row'], doctor: 'Ask a doctor about a bone check if a small fall broke a bone, menopause came early, or you take steroid tablets for a long time.'),
];

Guide guideOf(String id) => guides.firstWhere((g) => g.id == id);
List<Guide> guidesFor(bool minor) => [for (final g in guides) if (!minor || !g.adult) g];

/// Kiểu thở có hướng dẫn. Mỗi nhịp là (chữ, số giây, bong bóng to 0..1).
class BreathStyle {
  const BreathStyle(this.name, this.about, this.icon, this.beats, this.minutes);
  final String name, about;
  final IconData icon;
  final List<(String, int, double)> beats;
  final int minutes;
}

const breathStyles = [
  BreathStyle('Even breath', 'In for 5, out for 5. For everyday calm.', Icons.balance, [('Breathe in', 5, 1), ('Breathe out', 5, 0)], 5),
  BreathStyle('Long exhale', 'In for 4, out for 6. To slow down before bed.', Icons.bedtime_outlined, [('Breathe in', 4, 1), ('Breathe out', 6, 0)], 5),
  BreathStyle('Box breath', 'Four sides of 4 seconds. To focus before a big moment.', Icons.crop_square, [('Breathe in', 4, 1), ('Hold', 4, 1), ('Breathe out', 4, 0), ('Hold', 4, 0)], 3),
  BreathStyle('One-minute reset', 'In for 3, out for 5. Between two meetings.', Icons.timer_outlined, [('Breathe in', 3, 1), ('Breathe out', 5, 0)], 1),
];

/// Bài tự kiểm tra thể lực. Chỉ so với chính mình, không xếp hạng với người khác.
class BodyCheck {
  const BodyCheck(this.id, this.name, this.unit, this.how, this.icon, {this.seconds, this.stopwatch = false, this.lowIsGood = false, this.start = 10, this.max = 200, this.move});
  final String id, name, unit, how;
  final IconData icon;

  /// Đếm ngược chừng này giây; null là không giới hạn.
  final int? seconds;
  final bool stopwatch, lowIsGood;
  final int start, max;
  final String? move;
}

const bodyChecks = [
  BodyCheck('stands', 'Chair stands', 'reps', 'Arms crossed on your chest. How many times can you stand up fully in 30 seconds?', Icons.chair_alt_outlined, seconds: 30, start: 12, max: 60, move: 'sitstand'),
  BodyCheck('push', 'Push-ups', 'reps', 'As many clean ones as you can, on the floor or with raised hands. Use the same height next time.', Icons.fitness_center, max: 150, move: 'pushup'),
  BodyCheck('plank', 'Plank hold', 'seconds', 'Stop the clock when your hips drop.', Icons.horizontal_rule, stopwatch: true, start: 30, max: 900, move: 'plank'),
  BodyCheck('leg', 'One-leg balance', 'seconds', 'Stand beside a wall on your weaker leg. Stop when the other foot touches down.', Icons.accessibility_new, stopwatch: true, start: 20, max: 600, move: 'tree'),
  BodyCheck('wall', 'Wall sit', 'seconds', 'Thighs level with the floor, back on the wall.', Icons.airline_seat_recline_normal, stopwatch: true, start: 30, max: 900, move: 'wallsit'),
  BodyCheck('pulse', 'Resting pulse', 'beats a minute', 'Sit still for five minutes. Count your pulse for 30 seconds and double it.', Icons.monitor_heart_outlined, seconds: 30, lowIsGood: true, start: 70, max: 160),
];
