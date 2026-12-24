import 'package:material_ui/material_ui.dart';

/// Bài học ngắn về tiền. Kiến thức chung, không phải lời khuyên đầu tư cho riêng ai.
class Lesson {
  const Lesson(this.id, this.title, this.body, this.question, this.answers, this.right, this.why);

  /// Lưu vào dữ liệu nên không được đổi.
  final String id;
  final String title;
  final List<String> body;
  final String question;
  final List<String> answers;
  final int right;
  final String why;
}

class Chapter {
  const Chapter(this.name, this.icon, this.free, this.lessons);
  final String name;
  final IconData icon;
  final bool free;
  final List<Lesson> lessons;

  static int get lessonCount => all.fold(0, (s, c) => s + c.lessons.length);

  static const all = [
    Chapter('Start saving', Icons.savings, true, [
      Lesson(
          'first',
          'Pay yourself first',
          [
            'Most people save what is left at the end of the month. Often nothing is left.',
            'Turn it around. When money comes in, move your savings right away, then live on the rest. It is the same money, but saving no longer depends on willpower.',
            'Start with an amount so small you barely notice it. You can raise it later. The habit matters more than the size.',
          ],
          'When is the best time to save?',
          ['At the end of the month', 'Right after you get paid', 'When something goes on sale'],
          1,
          'Saving first means the money is gone before it can be spent on something else.'),
      Lesson(
          'small',
          'Small amounts add up',
          [
            r'Three dollars does not feel like much. Every day for a year it is $1,095.',
            'Small daily costs work the same way in the other direction. That does not mean you should give up every coffee. It means a tiny change you can keep beats a big one you drop after a week.',
            'Pick one small thing that you would not miss, and feed that amount to your piggy.',
          ],
          r'How much is $3 a day over one year?',
          [r'About $300', r'About $700', r'About $1,100'],
          2,
          r'3 × 365 = 1,095.'),
      Lesson(
          'name',
          'Give your money a name',
          [
            'Money called "savings" is easy to spend. Money called "Beach in July" is not.',
            'A name turns a number into something you can picture. Add a photo and a date, and every coin moves you closer to a real thing.',
            'If you save for several things, keep them apart. You will see at once which one is behind.',
          ],
          'Which goal is easiest to stick to?',
          ['Save more money', r'$600 for a bike by May', 'Spend less'],
          1,
          'It has an amount, a reason and a date, so you always know if you are on track.'),
      Lesson(
          'auto',
          'Let it run by itself',
          [
            'Every decision is a chance to say "not today". The fewer decisions saving needs, the better it works.',
            'Many banks let you set up a transfer that repeats on payday. Set the same amount in iPig and your piggy keeps count.',
            'Check it twice a year. If your income goes up, raise the transfer before you get used to the extra money.',
          ],
          'Why does automatic saving work?',
          ['You do not have to decide each time', 'Banks pay a bonus for it', 'It cannot be cancelled'],
          0,
          'No decision, no excuse. You can still change it whenever you need to.'),
    ]),
    Chapter('Spend on purpose', Icons.shopping_bag, true, [
      Lesson(
          'needs',
          'Needs and wants',
          [
            'A need keeps your life running: rent, food, getting to work. A want makes it nicer.',
            'The line is not always clear. You need shoes. You may want that pair. The need is the basic version, the rest is a want.',
            'Wants are fine. The point is to choose the ones you enjoy most and let go of the ones you hardly notice.',
          ],
          'You need a phone for work. What is the newest top model?',
          ['A need', 'Partly a need, partly a want', 'Neither'],
          1,
          'A working phone is the need. The extra price of the top model is a want.'),
      Lesson(
          'wait',
          'The waiting trick',
          [
            'The wish to buy something is strongest in the first minutes. Shops know this. That is why offers end tonight.',
            'Wait a few days before you buy anything you did not plan. If you still want it after that, buy it and enjoy it.',
            'Quite often you will have forgotten about it. Then the money can go to a goal you really care about. "Think it over" in the Spending tab does the waiting for you.',
          ],
          'A shop says the deal ends in one hour. What does that mostly do?',
          ['Helps you save', 'Stops you from thinking it over', 'Shows that the item is rare'],
          1,
          'Time pressure is there to make you decide before you have thought about it.'),
      Lesson(
          'hours',
          'Prices in hours',
          [
            r'A price tag of $120 is just a number. If you earn $15 an hour after tax, it is also eight hours of work.',
            'Ask yourself if the thing is worth a day of your time. Sometimes the answer is a clear yes.',
            'Use what you actually take home, not your pay before tax. Otherwise things look cheaper than they are.',
          ],
          r'You take home $20 an hour. How long do you work for a $150 jacket?',
          ['5 hours', '7 and a half hours', '15 hours'],
          1,
          '150 ÷ 20 = 7.5 hours.'),
      Lesson(
          'unit',
          'Look at the unit price',
          [
            'Big packs are often cheaper per piece, but not always. Packs also shrink while the price stays the same.',
            'Divide the price by the weight or the number of pieces. Now you can compare any two packs. The "Best buy" calculator does it for you.',
            'A lower unit price only helps if you use it all. Food you throw away is never a bargain.',
          ],
          r'Which is cheaper per piece: 6 for $4.50 or 10 for $8.00?',
          [r'6 for $4.50', r'10 for $8.00', 'They are the same'],
          0,
          r'4.50 ÷ 6 = $0.75. 8.00 ÷ 10 = $0.80. The small pack wins.'),
    ]),
    Chapter('Budget without pain', Icons.pie_chart, true, [
      Lesson(
          'track',
          'First, just look',
          [
            'Before you change anything, write down what you spend for one month. Do not judge it.',
            'Most people find one or two surprises. Fixing those is easier than cutting a little everywhere.',
            'Write things down right after you pay. In the evening you will have forgotten half of them.',
          ],
          'What should you do in your first month?',
          ['Cut everything by half', 'Write down what you spend', 'Cancel all your plans'],
          1,
          'You can only decide what to change once you know where the money goes.'),
      Lesson(
          '503020',
          'The 50/30/20 idea',
          [
            'A simple starting point: about half of your take-home pay for needs, 30 percent for wants, 20 percent for saving and paying off debt.',
            'It is a rule of thumb, not a law. Where rent is high, needs may take far more than half. Then your wants and savings have to be smaller for now.',
            'Use it to see which part is out of line, then move it a few percent at a time.',
          ],
          r'You take home $2,000 a month. How much goes to saving in this idea?',
          [r'$200', r'$400', r'$600'],
          1,
          r'20 percent of 2,000 is 400.'),
      Lesson(
          'yearly',
          'Costs that come once a year',
          [
            'Insurance, birthdays, holidays, car repairs. They feel like bad luck, but they come back every year.',
            'Add them up and divide by twelve. Put that amount aside every month, and the bill is already paid when it arrives.',
            'This works well with its own piggy. Give it the date of the bill, and iPig works out the daily amount.',
          ],
          r'Your insurance costs $360 once a year. How much do you put aside each month?',
          [r'$30', r'$36', r'$60'],
          0,
          '360 ÷ 12 = 30.'),
      Lesson(
          'reset',
          'When a month goes wrong',
          [
            'It will happen. A budget is a plan, and plans meet real life.',
            'Do not give up and wait for January. Look at what happened. Was it a one-time cost, or was the limit too tight from the start?',
            'If you miss the same limit three months in a row, change the limit. A budget you can keep is better than a perfect one you ignore.',
          ],
          'You went over your food limit three months in a row. What now?',
          ['Stop budgeting', 'Set a limit that fits real life', 'Skip meals'],
          1,
          'Raise the limit and take the difference from something you care about less.'),
    ]),
    Chapter('Get out of debt', Icons.trending_down, false, [
      Lesson(
          'interest',
          'What interest really is',
          [
            'Interest is the rent you pay for using someone else\'s money. The rate tells you how much that rent is per year.',
            r'If you owe $1,000 at 20 percent and pay nothing back for a year, about $200 is added. If it is added monthly, it is a little more, because you also pay interest on interest.',
            'So look at the rate first, not at the monthly payment. A small payment can hide a very expensive loan.',
          ],
          'Which number tells you how expensive a loan is?',
          ['The monthly payment', 'The yearly rate and the fees', 'The color of the card'],
          1,
          'A low monthly payment can simply mean that you pay for a much longer time.'),
      Lesson(
          'minimum',
          'The minimum payment trap',
          [
            r'Say you owe $1,000 at 20 percent. If you pay $25 a month, it takes about five and a half years, and you pay roughly $660 in interest.',
            r'Pay $50 a month and you are done in about two years, with around $230 in interest.',
            'The first dollars of every payment go to interest. Everything above that shrinks the debt. That is why a little extra helps so much.',
          ],
          'What happens when you double a small payment?',
          ['You save a little time', 'You are done in much less than half the time', 'Nothing changes'],
          1,
          'In the example, five and a half years turn into about two.'),
      Lesson(
          'snowball',
          'Snowball or avalanche',
          [
            'If you have several debts, pay the minimum on all of them. Put everything extra on just one.',
            'Avalanche: start with the highest rate. This costs the least interest. Snowball: start with the smallest debt. You see a win sooner, and that keeps many people going.',
            'When one is gone, move its payment to the next. The debt planner in the Spending tab compares both ways with your own numbers.',
          ],
          'Which way costs the least interest?',
          ['Highest rate first', 'Smallest debt first', 'A bit on each'],
          0,
          'The most expensive debt grows fastest, so removing it first saves the most.'),
      Lesson(
          'borrow',
          'Before you borrow',
          [
            'Ask three questions. What will I have paid in total at the end? What happens if I miss a payment? Will the thing still be useful when the loan is over?',
            'Paying in small parts makes prices feel smaller. Add up all the parts before you say yes, and count the ones you already have.',
            'If you are already struggling, talk to your lender early. Many places also have free, non-profit debt advice.',
          ],
          r'A phone costs $600, or 24 payments of $30. What does the plan cost extra?',
          ['Nothing', r'$60', r'$120'],
          2,
          r'24 × 30 = 720, so $120 more than paying at once.'),
    ]),
    Chapter('Stay safe', Icons.shield, false, [
      Lesson(
          'cushion',
          'Your safety cushion',
          [
            'An emergency fund is money for things you cannot plan: a broken fridge, a lost job, a sick pet.',
            'Without it, every surprise turns into debt. With it, a surprise is just annoying.',
            'Keep it where you can reach it within a day or two, but not in the account you use for shopping.',
          ],
          'What is an emergency fund for?',
          ['A sale on something you like', 'Costs you could not plan', 'Your next holiday'],
          1,
          'Sales and holidays can be planned. Give them their own piggy.'),
      Lesson(
          'months',
          'How big should it be?',
          [
            'A common target is three to six months of what you need to live. Not your income, just the costs that have to be paid.',
            'That can look impossible at first. So start with a small round number, then one month, then go on.',
            'If your income changes a lot or other people depend on you, aim for the higher end.',
          ],
          r'You need $1,500 a month to live. What is three months of cushion?',
          [r'$3,000', r'$4,500', r'$9,000'],
          1,
          '1,500 × 3 = 4,500.'),
      Lesson(
          'scams',
          'How to spot a scam',
          [
            'Scams change, but the pattern stays the same: someone contacts you, it is urgent, and you have to pay or share a code right now.',
            'Banks do not ask for your password or for codes they sent you. If a message worries you, hang up and call the number on your card or on the official website.',
            'Guaranteed high profit without risk does not exist. Nobody sells that to strangers.',
          ],
          '"Your bank" calls and asks for the code it just sent you. What do you do?',
          ['Read it out quickly', 'Hang up and call the bank yourself', 'Ask for their name first'],
          1,
          'The code is the key to your account. A real bank will not ask you for it.'),
      Lesson(
          'insure',
          'What insurance is for',
          [
            'Insurance makes sense for things that are unlikely but would ruin you: a long illness, a fire, harm you cause to someone else.',
            'It makes less sense for small things you could pay for yourself. On average you pay more in than you get back, because the company has costs too.',
            'Compare offers once in a while, and read what is not covered. That part matters most.',
          ],
          'Which of these is most worth insuring?',
          ['A cheap pair of headphones', 'Your home', 'A concert ticket'],
          1,
          'You could replace headphones yourself. Few people could replace a home.'),
    ]),
    Chapter('Let it grow', Icons.park, false, [
      Lesson(
          'compound',
          'Interest on interest',
          [
            'When interest stays in the account, next year it earns interest too. That is called compounding.',
            r'Put aside $100 a month for 30 years and you have paid in $36,000. At 5 percent a year it would have grown to about $83,000. Real returns go up and down, so this only shows how the math works.',
            'A quick way to guess: divide 72 by the rate. At 6 percent, money doubles in about 12 years.',
          ],
          'At 8 percent a year, about how long does money take to double?',
          ['9 years', '16 years', '25 years'],
          0,
          '72 ÷ 8 = 9.'),
      Lesson(
          'inflation',
          'Why prices creep up',
          [
            r'If prices rise 3 percent a year, something that costs $100 today costs about $134 in ten years.',
            'Money lying in a drawer stays the same number but buys less. That is why long-term savings are usually kept somewhere they earn interest.',
            'For a goal next summer it hardly matters. For a goal in twenty years it matters a lot.',
          ],
          'Prices rise 3 percent, your savings earn 1 percent. What can you buy after a year?',
          ['A bit more', 'A bit less', 'Exactly the same'],
          1,
          'Your number went up by 1 percent, but prices went up by 3.'),
      Lesson(
          'risk',
          'Risk needs time',
          [
            'Things that can grow a lot can also fall a lot. Shares have had years with big losses, and nobody knows in advance when the next one comes.',
            'So match the place to the date. Money you need in the next few years belongs somewhere it cannot fall. Only money you can leave alone for long can wait out bad years.',
            'Spreading money over many companies lowers the damage if one of them fails. It does not remove the risk.',
          ],
          'You need the money for a wedding next year. Where does it belong?',
          ['Somewhere it cannot fall', 'In shares of one company', 'In whatever rose most last year'],
          0,
          'One bad year would be enough to spoil the plan, and there is no time to recover.'),
      Lesson(
          'fees',
          'Small fees, big gap',
          [
            'A fee of 1 percent a year sounds tiny. It is taken every year, from the whole amount.',
            r'Take $10,000 that grows 6 percent a year for 30 years. With a fee of 0.2 percent you end with about $54,000. With 1 percent it is about $43,000.',
            'Look for the yearly cost before you sign anything. If you cannot find it, ask. If the answer is unclear, walk away.',
          ],
          'Why do small yearly fees matter?',
          ['They are paid only once', 'They add up year after year', 'They do not matter'],
          1,
          'You lose the fee, and also everything that money could have earned later.'),
    ]),
  ];
}
