import 'life.dart';

/// Các buổi hẹn mở rộng, ghép vào danh sách chính trong life.dart.
const moreDates = [
  DateIdea('Bike to the lake', 'Flat road, big sky, one flat tyre.', Stat.stamina, 'park', [
    Talk('A tyre goes flat. "This always happens to me."', [
      ('"Then let us make it a walk."', 2, 'The walk turns out to be the best part.'),
      ('"Did you not check it before?"', 0, 'A fair question at a bad time.'),
      ('Fix it in silence', 1, 'Handy! A smile would have helped, too.'),
    ]),
    Talk('"I am a bit scared of deep water."', [
      ('"Thanks for telling me. We stay where you feel good."', 2, 'Being believed feels better than being pushed.'),
      ('"Come on, it is only water."', 0, 'Fear does not shrink when someone laughs at it.'),
      ('"I used to be scared, too."', 1, 'Nice to share. Now ask what would help.'),
    ]),
  ]),
  DateIdea('Street food tour', 'Five stalls, two forks, no plan.', Stat.focus, 'street', [
    Talk('"I am trying to eat less sugar. Do not laugh."', [
      ('"Not laughing. Shall we find something savoury?"', 2, 'Support tastes better than any dessert.'),
      ('"One donut will not kill you."', 0, 'They have heard that one before.'),
      ('Eat your donut behind a tree', 1, 'Considerate, and a little bit silly.'),
    ]),
    Talk('They look at your phone lighting up again and again.', [
      ('Switch it off and put it away', 2, 'Now you are really here.'),
      ('"Sorry, just one second."', 1, 'It was four minutes.'),
      ('Turn it face down and keep checking', 0, 'They noticed. People always notice.'),
    ]),
  ]),
  DateIdea('Yoga for two', 'Balance is easier with a hand to hold.', Stat.flexibility, 'park', stage: 1, [
    Talk('You both fall over in tree pose.', [
      ('Stay on the grass and laugh', 2, 'Falling together is a kind of balance.'),
      ('"You pulled me!"', 0, 'Maybe. It did not matter until you said it.'),
      ('Get up at once and try again', 1, 'Good discipline. The laugh was good, too.'),
    ]),
    Talk('"Is it okay if I hold your shoulder here?"', [
      ('"Yes, and thanks for asking."', 2, 'Asking makes touch feel safe for both.'),
      ('Say nothing and freeze', 1, 'They take the hand away, kindly.'),
      ('"You do not need to ask."', 1, 'Sweet. Asking is still a good habit.'),
    ]),
  ]),
  DateIdea('Moving day', 'Fourth floor, no lift, one sofa.', Stat.strength, 'home', stage: 2, [
    Talk('The sofa is stuck on the stairs. Everyone shouts.', [
      ('"Stop. On three, we all lower it."', 2, 'Calm is a kind of strength.'),
      ('Push harder', 0, 'The wall now has a memory of today.'),
      ('Go and get a drink', 1, 'A break helps. Next time, tell the others.'),
    ]),
    Talk('"My mum will say the flat is too small."', [
      ('"What do you think of it?"', 2, 'Their opinion is the one that counts here.'),
      ('"Your mum is always like that."', 0, 'They may say it. You may not.'),
      ('"We can buy a smaller table."', 1, 'Practical. The worry was a different one.'),
    ]),
  ]),
  DateIdea('Meet the friends', 'Board games, loud laughter, many names.', Stat.charm, 'home', stage: 2, [
    Talk('A friend jokes about your date in a mean way.', [
      ('"Hey, that one was not funny."', 2, 'Short, calm and on the right side.'),
      ('Laugh along', 0, 'You see the smile next to you fade.'),
      ('Change the subject', 1, 'The moment passes. Talk about it on the way home.'),
    ]),
    Talk('"Did you like them? Be honest."', [
      ('"Most of them. Tell me more about the quiet one."', 2, 'Honest and curious. A great mix.'),
      ('"They were all perfect!"', 1, 'Kind, though not quite the question.'),
      ('"Not really my kind of people."', 0, 'Honest, but sharp edges need wrapping.'),
    ]),
  ]),
  DateIdea('Weekend in the hills', 'One tent, two sleeping bags, many stars.', Stat.stamina, 'evening', stage: 3, [
    Talk('"I would love to be close, but I am so tired tonight."', [
      ('"Then we sleep. Look at those stars first."', 2, 'Closeness has many shapes.'),
      ('"We came all this way..."', 0, 'A trip is not a ticket to anything.'),
      ('Turn around without a word', 1, 'You respect the no. Say that it is fine, too.'),
    ]),
    Talk('Rain all morning. The big hike is off.', [
      ('Cards, tea and long stories', 2, 'You remember the rain for years.'),
      ('"I knew we should have gone to the beach."', 0, 'Now it is raining inside the tent, too.'),
      ('Hike anyway, alone', 1, 'You come back wet, happy and a bit guilty.'),
    ]),
  ]),
  DateIdea('First dance lesson', 'Left foot, right foot, wrong foot.', Stat.flexibility, 'evening', stage: 3, [
    Talk('You step on their toes for the third time.', [
      ('"Sorry! Slow it down with me?"', 2, 'Slow is smooth, and smooth is romantic.'),
      ('"The music is too fast."', 0, 'The music is innocent.'),
      ('Sit out the next song', 1, 'A rest is fine. They would rather stumble with you.'),
    ]),
    Talk('"Would you ever want children?"', [
      ('Say what you really feel and listen to them', 2, 'You need not agree tonight. You need to know.'),
      ('Say what you think they want to hear', 0, 'The truth takes the slow bus, but it arrives.'),
      ('"Can we talk about it on Sunday?"', 1, 'Fine, as long as Sunday really comes.'),
    ]),
  ]),
];

/// Tình huống bất chợt: mỗi lựa chọn đổi năng lượng, tiền hoặc chỉ số.
class Moment {
  const Moment(this.line, this.choices);
  final String line;
  final List<Option> choices;
}

class Option {
  const Option(this.text, this.result, {this.energy = 0, this.coins = 0, this.stat, this.gain = 2});
  final String text, result;
  final int energy, coins;
  final Stat? stat;
  final double gain;
}

const moments = [
  Moment('Your boss asks you to stay late, for the third time this week.', [
    Option('"I can stay until six today, not longer."', 'A clear limit, said kindly. You get home for dinner.', stat: Stat.focus),
    Option('Stay until midnight', 'Extra pay, empty battery.', energy: -20, coins: 14),
  ]),
  Moment('Your knee hurts a little after yesterday.', [
    Option('Take an easy day and stretch', 'It feels fine again by the evening.', energy: 6, stat: Stat.flexibility),
    Option('Train through it', 'Tomorrow it hurts more. Pain is information.', energy: -18),
  ]),
  Moment('A friend wants to sell you a "miracle fat burner".', [
    Option('"No, thanks. I like my sleep and my money."', 'Food, movement and sleep are cheaper and safer.', stat: Stat.focus),
    Option('Buy it', 'Your heart races, your wallet is lighter, nothing else changes.', energy: -10, coins: -12),
  ]),
  Moment('The lift is broken. You live on the sixth floor.', [
    Option('Take the stairs with your shopping', 'Free leg day!', energy: -6, stat: Stat.stamina, gain: 3),
    Option('Wait for the repair', 'You learn a lot about your neighbour\'s cat.', stat: Stat.charm, gain: 1),
  ]),
  Moment('Your team at work wants to order pizza again.', [
    Option('Suggest one salad and one pizza to share', 'Everybody eats both. You have energy all afternoon.', energy: 12, coins: -4),
    Option('Skip lunch', 'By four o\'clock you cannot read your own notes.', energy: -14),
  ]),
  Moment('An older neighbour is afraid of slipping on the stairs.', [
    Option('Practise balance together every Sunday', 'You both stand better now.', stat: Stat.flexibility, gain: 3),
    Option('Carry their bags up', 'They bake you a cake.', energy: 4, stat: Stat.strength, gain: 1),
  ]),
  Moment('You see a video that says you must train every day, no excuses.', [
    Option('Keep your rest day', 'Muscle grows while you rest.', energy: 14),
    Option('Follow the video', 'Day four: you fall asleep on the bus.', energy: -16, stat: Stat.stamina, gain: 1),
  ]),
  Moment('Your best friend has not answered for two weeks.', [
    Option('Ring the doorbell with soup', 'They needed that more than you knew.', energy: -4, coins: -3, stat: Stat.charm, gain: 4),
    Option('Send a thumbs up', 'Better than nothing. Call tomorrow.', stat: Stat.charm, gain: 1),
  ]),
  Moment('There is a free running event in the park.', [
    Option('Join at your own pace', 'You come in at place 214 and grin all day.', energy: -10, stat: Stat.stamina, gain: 4),
    Option('Hand out water', 'You meet half the town.', stat: Stat.charm, gain: 3),
  ]),
  Moment('You cannot fall asleep. The phone is right there.', [
    Option('Breathe slowly, phone in the kitchen', 'Out like a light.', energy: 14),
    Option('Just one video', 'It was thirty.', energy: -14),
  ]),
  Moment('A colleague lifts a heavy box with a round back.', [
    Option('Show them the safe way', 'They use it from now on. So do you.', stat: Stat.strength),
    Option('Take the other side', 'Two people, half the load.', stat: Stat.charm),
  ]),
  Moment('You find a wallet in the changing room.', [
    Option('Bring it to the front desk', 'The owner sends a thank-you note.', stat: Stat.charm, gain: 3),
    Option('Leave it there and hope for the best', 'You think about it all evening.', energy: -5),
  ]),
  Moment('Your back is stiff from the new chair.', [
    Option('Set up your desk properly', 'Ten minutes well spent.', energy: 8, stat: Stat.focus),
    Option('Put a cushion on it', 'Soft, and still wrong.', energy: -4),
  ]),
  Moment('A stranger comments on your body in the gym.', [
    Option('"Please do not comment on my body."', 'Short and clear. The trainer has a word with them, too.', stat: Stat.focus, gain: 3),
    Option('Move to another machine', 'Your workout, your rules.', stat: Stat.strength, gain: 1),
  ]),
];

/// Đồ mua một lần, giúp ích lâu dài.
class Gear {
  const Gear(this.id, this.name, this.about, this.price);
  final String id, name, about;
  final int price;
}

const shop = [
  Gear('mat', 'Good mat', 'Mobility training gives 15% more', 25),
  Gear('shoes', 'Running shoes', 'Cardio costs 5 less energy', 35),
  Gear('bells', 'Dumbbell set', 'Strength training gives 15% more', 50),
  Gear('book', 'Cookbook', 'A balanced plate gives 10 more energy', 40),
  Gear('outfit', 'Sharp outfit', 'Charm +5, once', 45),
  Gear('bike', 'City bike', 'Work costs 4 less energy', 80),
  Gear('bed', 'Better bed', 'Every night gives 10 more energy', 95),
  Gear('garden', 'Balcony garden', 'Focus +1 every new day', 120),
];
