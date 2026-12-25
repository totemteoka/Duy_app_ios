/// Câu hỏi sau một bài đọc. Đáp án đúng luôn viết đầu tiên, màn hình sẽ xáo thứ tự.
class Ask {
  const Ask(this.question, this.options, this.why);
  final String question, why;
  final List<String> options;
  String get answer => options.first;
}

const guideQuiz = <String, List<Ask>>{
  'effort': [
    Ask('You can talk but not sing. How hard is that?', ['Moderate', 'Easy', 'Hard'], 'If you could sing, it would be easy. Only a few words means hard.'),
    Ask('Which week reaches the goal?', ['Five walks of 30 minutes, plus two strength days', 'One long walk of 60 minutes', 'Two strength days and nothing else'], 'Aim for 150 moderate minutes and muscle work on two days.'),
    Ask('What should follow a hard day?', ['An easy day', 'An even harder day', 'No food'], 'Hard today means easy tomorrow.'),
  ],
  'warmup': [
    Ask('What is a good warm-up?', ['Marching, then a small and slow version of your moves', 'Holding long stretches', 'Your heaviest set first'], 'Start gently and get closer to the real move step by step.'),
    Ask('How long do you hold a stretch afterwards?', ['15 to 20 seconds', '2 seconds', '10 minutes'], 'Long enough to relax, short enough to stay pleasant.'),
    Ask('Bouncing in a stretch is...', ['not a good idea', 'the best way to go deeper', 'needed for flexible legs'], 'Pull gently and stay still.'),
  ],
  'progress': [
    Ask('Which is a good way to make a move harder?', ['Lower more slowly', 'Use a worse form', 'Hold your breath'], 'More reps, a slower way down or a little more weight all work.'),
    Ask('When should you end a set?', ['When your form starts to change', 'Only when you fall over', 'After exactly 10 reps, always'], 'Good reps count. Stop with maybe two good ones left.'),
    Ask('You had a week off. What now?', ['Just carry on. Your work is not lost', 'Start again from zero', 'Train twice a day to catch up'], 'A week off does not erase your work.'),
  ],
  'heart': [
    Ask('A normal resting pulse for most adults is...', ['60 to 100', '20 to 40', '120 to 150'], 'Active people are often lower.'),
    Ask('Roughly what is the highest rate at age 40?', ['180', '140', '220'], '220 minus your age: 220 - 40 = 180. It is only an average.'),
    Ask('You take medicine that slows your heart. What do you go by?', ['The talk test and your doctor', 'The formula', 'The fastest person in class'], 'The formula does not fit when a medicine slows your pulse.'),
  ],
  'stuck': [
    Ask('What helps on a lazy day?', ['Shoes on and five minutes', 'Waiting for motivation', 'Planning a two-hour session'], 'Starting is the hard part. You may stop after five minutes.'),
    Ask('You missed yesterday. What now?', ['Continue with the next session', 'Do double today', 'Give up on this month'], 'Missing one day is life.'),
    Ask('Nothing has brought you joy for two weeks. What is wise?', ['Talk to a doctor', 'Train harder', 'Keep it a secret'], 'That is not laziness, and help works.'),
  ],
  'plate': [
    Ask('What fills half of the plate?', ['Vegetables and fruit', 'Rice or noodles', 'Meat'], 'Grains and protein get a quarter each.'),
    Ask('How much fruit and veg a day?', ['Five portions, about 400 g', 'One apple', 'As little as possible'], 'Fresh, frozen or canned, it all counts.'),
    Ask('Which one belongs in the protein quarter?', ['Tofu or beans', 'White bread', 'Orange juice'], 'Fish, eggs and lean meat work, too.'),
  ],
  'proteins': [
    Ask('You train and weigh 60 kg. A good daily range is about...', ['84 to 120 g', '10 to 20 g', '300 to 400 g'], '1.4 to 2 g for each kilo of body weight.'),
    Ask('Do you need protein powder?', ['No, it is only practical', 'Yes, or you cannot build muscle', 'Yes, three times a day'], 'Eggs, beans, tofu, fish and yogurt do the same job.'),
    Ask('Who should ask a doctor before eating more protein?', ['People with kidney disease', 'People who run', 'People who eat eggs'], 'Damaged kidneys can struggle with a lot of protein.'),
  ],
  'around': [
    Ask('What sits well one hour before training?', ['A banana or toast', 'A large greasy meal', 'Nothing is ever allowed'], 'Bigger meals need two to three hours.'),
    Ask('When must you eat after training?', ['Your next normal meal is usually fine', 'Within five minutes', 'Not before the next day'], 'There is no need to hurry.'),
    Ask('How much should you drink?', ['To thirst, more on hot days', 'Five litres, always', 'Nothing during sport'], 'Thirst is a good guide for normal sessions.'),
  ],
  'drinks': [
    Ask('Which urine colour shows that you drink enough?', ['Pale yellow', 'Dark amber', 'Brown'], 'Dark means drink more.'),
    Ask('Does tea count?', ['Yes', 'No, only plain water counts', 'Only if it is cold'], 'Water, tea, coffee and low-fat milk all count.'),
    Ask('How much juice a day is plenty?', ['A small glass, 150 ml', 'One litre', 'As much as you like, it is fruit'], 'Juice holds a lot of sugar without the fibre.'),
  ],
  'salt': [
    Ask('How much salt a day is the upper limit for adults?', ['Just under a teaspoon', 'Three tablespoons', 'None at all'], 'That is less than 5 g, or 2 g of sodium.'),
    Ask('Where does most salt hide?', ['In sauces, bread, noodles and snacks', 'In fruit', 'In tap water'], 'The salt shaker is only part of the story.'),
    Ask('How do you save salt with noodle soup?', ['Leave some of the broth', 'Drink the broth first', 'Add more fish sauce'], 'Much of the salt swims in the broth.'),
  ],
  'party': [
    Ask('What helps between two alcoholic drinks?', ['A glass of water', 'An energy drink', 'Another small beer'], 'It slows you down and keeps you hydrated.'),
    Ask('The day after a big dinner, you...', ['eat normally and take a walk', 'fast all day', 'train for three hours'], 'No punishment. One evening changes nothing.'),
    Ask('You had two beers. Driving home is...', ['never okay', 'fine if you feel good', 'fine after a coffee'], 'Coffee does not make you sober. Never drive after drinking.'),
  ],
  'peace': [
    Ask('Which is a warning sign?', ['Skipping meals to make up for eating', 'Eating cake at a birthday', 'Forgetting to count calories'], 'Making up for food is how many eating problems begin.'),
    Ask('Who can have an eating problem?', ['Anyone, at any weight', 'Only very thin people', 'Only teenagers'], 'You cannot see it from outside.'),
    Ask('A friend seems afraid of eating. What helps?', ['Listen, and suggest talking to a doctor together', 'Comment on their body', 'Force them to finish the plate'], 'Eating problems are treatable, and company makes the first step easier.'),
  ],
  'sleeping': [
    Ask('How much sleep do adults need?', ['7 hours or more', '5 hours', '4 hours plus coffee'], 'Teenagers need 8 to 10.'),
    Ask('What helps most at the weekend?', ['Going to bed at the usual time', 'Sleeping until noon', 'Training at midnight'], 'Your body clock loves a steady rhythm.'),
    Ask('Which bedroom is best?', ['Cool, dark and quiet', 'Warm with the TV on', 'Bright and lively'], 'Screens off 30 minutes before is a good start.'),
  ],
  'stress': [
    Ask('Where should the breath go?', ['Down into your belly', 'Up into your shoulders', 'You should hold it'], 'Let your belly rise. Do not force it.'),
    Ask('How long should you keep breathing like this?', ['About five minutes', 'Two breaths', 'One hour'], 'Daily practice makes it work better.'),
    Ask('Worry fills most of your days. What now?', ['Ask a doctor for help', 'Just breathe harder', 'Wait a few years'], 'Breathing helps, but you deserve real support, too.'),
  ],
  'mood': [
    Ask('Which movement is best for your mood?', ['The kind you will repeat', 'The most painful one', 'Only running'], 'Pleasure keeps you coming back.'),
    Ask('On a dark day, a good goal is...', ['one song long', 'a personal record', 'nothing, and tell nobody'], 'Small is fine. Tell one person how you are.'),
    Ask('Does exercise replace treatment for depression?', ['No, it can help next to it', 'Yes, always', 'Yes, if you sweat enough'], 'Movement supports treatment. It does not replace it.'),
  ],
  'deskset': [
    Ask('Where should the top of your screen be?', ['Near eye level', 'At your belly', 'High above your head'], 'Then your neck can stay long.'),
    Ask('What is the best posture?', ['The next one', 'Perfectly upright for eight hours', 'Leaning on one elbow'], 'Change it often, even when it is good.'),
    Ask('You work on a laptop. What helps?', ['A stand and a separate keyboard', 'Putting it on your knees', 'Making the screen darker'], 'It brings the screen up and keeps your hands low.'),
  ],
  'standing': [
    Ask('You stand all day. What eases your back?', ['One foot on a low step now and then', 'Locking your knees', 'Standing perfectly still'], 'Shift your weight and keep your knees soft.'),
    Ask('What is good at home?', ['Feet up on a pillow for ten minutes', 'Two more hours on your feet', 'Tight shoes'], 'Calf raises and stretches help, too.'),
    Ask('One calf is swollen, warm and painful. You...', ['see a doctor the same day', 'massage it hard', 'wait for a month'], 'It can be a blood clot.'),
  ],
  'shift': [
    Ask('When is bright light useful on a night shift?', ['Early in the shift', 'On the way to bed', 'Never'], 'Less light toward the end prepares you for sleep.'),
    Ask('You are fighting sleep after work. How do you get home?', ['Nap first, or take a bus or taxi', 'Drive fast with open windows', 'Loud music'], 'Sleepy driving can be deadly.'),
    Ask('When do you train as a shift worker?', ['After you wake up', 'Right before bed', 'Instead of sleeping'], 'Sleep comes first.'),
  ],
  'heavy': [
    Ask('What do you do first?', ['Test the weight at one corner', 'Lift as fast as you can', 'Hold your breath and hope'], 'Then you know if you need help or a trolley.'),
    Ask('How do you turn with a box?', ['With your feet', 'By twisting your back', 'With a swing'], 'Small steps keep hips and shoulders together.'),
    Ask('Where should the load be?', ['Close to your body', 'At arm\'s length', 'On one shoulder'], 'The further away it is, the heavier it is for your back.'),
  ],
  'backpain': [
    Ask('Your back aches. What usually helps?', ['Staying active as well as you can', 'A week in bed', 'Pushing into sharp pain'], 'Long bed rest makes it worse.'),
    Ask('Which sign needs emergency care?', ['Numbness around your genitals or bottom', 'A stiff back in the morning', 'Sore muscles after digging'], 'Also trouble peeing, weak legs, chest pain or a serious accident.'),
    Ask('How long does back pain usually last?', ['It often improves within a few weeks', 'For life', 'Exactly one day'], 'See a doctor if it gets worse or does not improve.'),
  ],
  'sprainaid': [
    Ask('How long do you cool a fresh sprain at once?', ['Up to 20 minutes', 'Two hours', 'All night'], 'Wrap the ice in a cloth and repeat every two to three hours.'),
    Ask('What should wait for the first days?', ['Heat, alcohol and massage', 'Rest', 'Raising your leg'], 'They can make the swelling worse.'),
    Ask('You cannot put weight on it. You...', ['go to emergency care', 'jog it off', 'stretch it hard'], 'It might be broken.'),
  ],
  'sore': [
    Ask('Which one sounds like normal soreness?', ['Dull, both legs, started the next day', 'A sharp sting in one knee', 'A swollen ankle'], 'Soreness fades within about three days.'),
    Ask('What feels good on sore muscles?', ['Gentle movement', 'A maximum test', 'No movement for a week'], 'An easy walk brings blood to your muscles.'),
    Ask('Terrible muscle pain and dark urine after training mean...', ['an emergency', 'a great workout', 'too little protein'], 'Damaged muscle can harm your kidneys. Get help right away.'),
  ],
  'ill': [
    Ask('You have a fever. Training?', ['No, rest', 'Yes, sweat it out', 'Only hard intervals'], 'Fitness waits. It does not run away in a week.'),
    Ask('How do you come back?', ['Half your usual time', 'Straight to a race', 'Double, to catch up'], 'Add a little every second day.'),
    Ask('Your heart races for no reason after an infection. You...', ['get checked before training', 'ignore it', 'drink more coffee'], 'Infections can touch the heart.'),
  ],
  'hot': [
    Ask('When is the best time for summer training?', ['Early morning or evening', 'Noon', 'Right after lunch in the sun'], 'Shade, water and light clothes help, too.'),
    Ask('You feel dizzy in the heat. First step?', ['Stop, go to the shade and drink', 'Finish the last kilometre', 'Put on a jacket'], 'Cool your neck and arms.'),
    Ask('Someone is hot, confused and stumbling. You...', ['call an ambulance and cool them', 'let them sleep it off', 'give them beer'], 'That can be heatstroke. Every minute counts.'),
  ],
  'stamina': [
    Ask('What does training change for closeness?', ['Circulation, mood and comfort', 'Your partner', 'Nothing at all'], 'It makes many things easier, without any pressure.'),
    Ask('What matters more than fitness?', ['Feeling safe with each other', 'A flat belly', 'A record time'], 'Safety, time and talking come first.'),
    Ask('How do you find out what the other one likes?', ['Ask', 'Guess', 'Watch films'], 'Nobody can read minds.'),
  ],
  'erection': [
    Ask('It happens now and then. That is...', ['common', 'the end of your love life', 'always a disease'], 'Stress, tiredness and alcohol are frequent reasons.'),
    Ask('It keeps happening. What is wise?', ['See a doctor', 'Buy pills online', 'Avoid your partner'], 'It can be an early sign of heart disease or diabetes.'),
    Ask('Why are pills from the internet risky?', ['They are often fake and can clash with heart medicine', 'They taste bad', 'They are too weak'], 'Get treatment from a doctor or a real pharmacy.'),
  ],
  'leaks': [
    Ask('What comes after squeezing and lifting?', ['Letting go completely', 'Squeezing harder', 'Holding your breath'], 'A muscle that never relaxes gets tired, too.'),
    Ask('When is a quick squeeze useful?', ['Just before you cough or lift', 'While you sleep', 'Never'], 'It closes the door before the pressure comes.'),
    Ask('Should you drink much less?', ['No, strong urine irritates the bladder', 'Yes, as little as possible', 'Only drink at night'], 'Drink normally through the day.'),
  ],
  'talk': [
    Ask('When does a yes count?', ['When it is free, awake and sober enough', 'When it was said last week', 'When they do not say no'], 'Silence is not a yes.'),
    Ask('Someone changes their mind halfway. You...', ['stop, and that is fine', 'remind them of the yes', 'keep going a little'], 'Anyone may change their mind at any time.'),
    Ask('It hurts. What do you do?', ['Stop and take more time', 'Bite your lip', 'Drink something first'], 'Get it checked if the pain returns.'),
  ],
  'together': [
    Ask('Your partner is slower. You...', ['go at your own pace and meet at the end', 'shout "faster"', 'leave them behind for good'], 'Different pace is fine.'),
    Ask('What motivates best?', ['Cheering', 'Comments about their body', 'Silence and a stopwatch'], 'Coach only when you are asked.'),
    Ask('A nice first step together?', ['A walk after dinner', 'A marathon next week', 'A shared diet'], 'Small and repeatable beats big and once.'),
  ],
  'period': [
    Ask('May you train during your period?', ['Yes, if you feel like it', 'No, never', 'Only swimming'], 'Go by your energy.'),
    Ask('What may ease cramps for some people?', ['Gentle movement', 'Skipping meals', 'Ice-cold showers'], 'Try a walk, cat-cow or child\'s pose.'),
    Ask('No period for three months, and lots of training. What now?', ['See a doctor', 'Celebrate', 'Train even more'], 'Eating too little for your training harms your bones.'),
  ],
  'teens': [
    Ask('How much movement a day should a teenager aim for?', ['About 60 minutes', '5 minutes', '4 hours of weights'], 'On average across the week. Play counts.'),
    Ask('How do you start with weights as a teenager?', ['With a qualified adult watching', 'With the heaviest one', 'Alone, from videos'], 'Learn the form first.'),
    Ask('Muscle pills and fat burners are...', ['a no', 'a must', 'fine in small amounts'], 'Food, sleep and time do the job safely.'),
  ],
  'pregnant': [
    Ask('You are new to exercise and pregnant. How do you start?', ['With 10 easy minutes a day', 'With a hard class', 'Not at all, movement is dangerous'], 'In a healthy pregnancy, moving is good for both of you. Ask your midwife first.'),
    Ask('Which one should you avoid?', ['Sports with a risk of falling', 'Walking', 'Swimming'], 'Also bumps to the belly and scuba diving.'),
    Ask('Later in pregnancy, lying flat on your back is...', ['only for a few minutes', 'the best position', 'needed for every exercise'], 'The weight can press on a big blood vessel.'),
  ],
  'older': [
    Ask('Can you still get stronger at 80?', ['Yes', 'No, it is too late', 'Only with pills'], 'Strength and balance come back at any age.'),
    Ask('What prevents falls at home?', ['Good light and no loose rugs', 'Walking in socks', 'Never leaving the chair'], 'Balance practice and an eye check help, too.'),
    Ask('You fell but are not hurt. Do you tell your doctor?', ['Yes', 'No, it is embarrassing', 'Only after the third time'], 'One fall often announces the next. There is a lot you can do.'),
  ],
  'bigger': [
    Ask('Which one is kind to your joints?', ['Water sports and cycling', 'Jumping from boxes', 'Sprinting downhill'], 'Walking is great, too.'),
    Ask('Why do strength training while losing weight?', ['It protects your muscle', 'It replaces food', 'It has no use'], 'Two days a week are enough.'),
    Ask('A healthy pace, if you want to lose weight?', ['Up to half a kilo a week', 'Five kilos a week', 'As fast as possible'], 'Slow change lasts longer.'),
  ],
  'return': [
    Ask('Your first session after a year off is...', ['half of what you used to do', 'your old record', 'every day for a month'], 'Muscles come back faster than tendons.'),
    Ask('What do you raise first?', ['Time', 'Weight', 'Speed'], 'Time first, then speed, then weight.'),
    Ask('You have high blood pressure and want to restart. First step?', ['A check with your doctor', 'A hard test', 'Buying new shoes'], 'It is quick and gives you a safe start.'),
  ],

  'muscledays': [
    Ask('How often should each muscle group work?', ['Two days a week or more', 'Once a month', 'Every day until it hurts'], 'Two days a week for all major groups is the advice for adults.'),
    Ask('Which one counts as muscle work?', ['Carrying heavy shopping', 'Watching sport', 'A warm bath'], 'If you need a short rest before you could do it again, it counts.'),
    Ask('You have only ten minutes a day. Is that useful?', ['Yes, short sessions add up', 'No, only an hour counts', 'Only on Mondays'], 'Four short sessions are as good as a long one.'),
  ],
  'fibre': [
    Ask('How much fibre a day is a good goal for adults?', ['About 30 g', 'About 3 g', 'About 300 g'], 'Most people eat less than that.'),
    Ask('Which snack has the most fibre?', ['An apple with its skin', 'A glass of apple juice', 'A slice of cheese'], 'Juice loses most of its fibre and cheese has none.'),
    Ask('How should you eat more of it?', ['Slowly, with plenty to drink', 'All at once', 'Without drinking'], 'Your bowel needs time and water.'),
  ],
  'fats': [
    Ask('Which fat should you use more often?', ['Olive or rapeseed oil', 'Butter', 'Coconut oil'], 'Coconut oil is a plant fat, but most of it is saturated.'),
    Ask('How often is oily fish a good idea?', ['About once a week', 'Never', 'At every meal'], 'Sardines, mackerel and salmon are good choices.'),
    Ask('What is the easiest way to use less oil?', ['Measure it with a spoon', 'Pour with closed eyes', 'Fry twice'], 'A free pour is often three spoons or more.'),
  ],
  'vitd': [
    Ask('Where does most vitamin D come from?', ['Sunlight on your skin', 'Drinking water', 'White bread'], 'Food gives only a small part.'),
    Ask('What amount is enough for most people?', ['10 micrograms a day', '1,000 micrograms a day', 'As much as possible'], 'More than 100 micrograms a day can be harmful.'),
    Ask('Who may need a supplement?', ['Someone who is indoors nearly all day', 'Someone who works outside in summer', 'Nobody, ever'], 'Little sun on your skin means little vitamin D.'),
  ],
  'iron': [
    Ask('How do you find out if your iron is low?', ['With a blood test', 'By looking in the mirror', 'By eating a steak'], 'The signs have many causes. Only a test tells.'),
    Ask('Which food brings iron?', ['Lentils', 'Cucumber', 'Butter'], 'Beans, lentils, dark leaves and meat are good sources.'),
    Ask('What makes it harder to take in iron?', ['A lot of tea or coffee', 'A walk', 'An orange'], 'Have them between meals instead.'),
  ],
  'gut': [
    Ask('Which position helps on the toilet?', ['Feet on a low stool, knees above hips', 'Legs stretched out', 'Standing'], 'It straightens the way out.'),
    Ask('What should you do when you feel the urge?', ['Go soon', 'Wait until evening', 'Drink less'], 'Holding it in makes stools harder.'),
    Ask('When is it time for a doctor?', ['When you see blood', 'After one day without', 'After eating beans'], 'Blood, weight loss or lasting trouble should be checked.'),
  ],
  'lonely': [
    Ask('What is loneliness?', ['A signal that you need connection', 'Proof that nobody likes you', 'Something only old people feel'], 'It can happen at any age, even in a crowd.'),
    Ask('What is a good first step?', ['Send one person a real question', 'Wait for someone to call', 'Scroll until midnight'], 'Small and today beats big and someday.'),
    Ask('You tried a new group and felt awkward. What now?', ['Go two more times before you decide', 'Never go anywhere again', 'Tell everybody off'], 'Nearly everyone feels awkward the first time.'),
  ],
  'pressure': [
    Ask('How do you know that your blood pressure is high?', ['By measuring it', 'By a red face', 'You always feel it'], 'Most people with high blood pressure feel nothing.'),
    Ask('What counts as high?', ['140/90 or more on two different days', '120/80 once', 'Any value after coffee'], 'One value is not enough for a diagnosis.'),
    Ask('What should you do before you measure?', ['Sit quietly for five minutes', 'Climb the stairs', 'Drink a coffee'], 'Rest first, then measure without talking.'),
  ],
  'smoke': [
    Ask('How long does an urge usually last?', ['A few minutes', 'A whole day', 'A week'], 'Walk, drink water or breathe until it passes.'),
    Ask('What helps the most?', ['Support from a person plus patches or medicine', 'Doing it alone and in secret', 'Changing the brand'], 'Combining both gives you the best chance.'),
    Ask('You smoked one at a party. What now?', ['Go on with quitting right away', 'Buy a full pack', 'Wait until next year'], 'A slip is not the end.'),
  ],
  'bones': [
    Ask('What makes bones stronger?', ['Load from walking, stairs and strength work', 'Lying down', 'Only swimming'], 'Bones need to carry something to grow stronger.'),
    Ask('Which food brings calcium?', ['Yogurt', 'Apple juice', 'White rice'], 'Milk products, calcium tofu, greens and small fish with bones.'),
    Ask('What else protects bones?', ['Good balance, so you do not fall', 'Strict diets', 'Smoking'], 'Fewer falls means fewer broken bones.'),
  ],
};
