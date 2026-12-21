// Static zodiac sign data (pure Dart).

enum ZElement { fire, earth, air, water }

extension ZElementX on ZElement {
  String get label {
    switch (this) {
      case ZElement.fire:
        return 'Fire';
      case ZElement.earth:
        return 'Earth';
      case ZElement.air:
        return 'Air';
      case ZElement.water:
        return 'Water';
    }
  }
}

class ZodiacSign {
  const ZodiacSign({
    required this.index,
    required this.name,
    required this.glyph,
    required this.dates,
    required this.startMonth,
    required this.startDay,
    required this.endMonth,
    required this.endDay,
    required this.element,
    required this.modality,
    required this.planet,
    required this.luckyDay,
    required this.luckyColors,
    required this.luckyNumbers,
    required this.traits,
    required this.strengths,
    required this.weaknesses,
    required this.likes,
    required this.dislikes,
    required this.overview,
    required this.inLove,
    required this.atWork,
    required this.bestMatches,
    required this.symbolName,
  });

  /// 0 = Aries ... 11 = Pisces.
  final int index;
  final String name;
  final String glyph;
  final String symbolName;
  final String dates;
  final int startMonth, startDay, endMonth, endDay;
  final ZElement element;
  final String modality;
  final String planet;
  final String luckyDay;
  final List<String> luckyColors;
  final List<int> luckyNumbers;
  final List<String> traits;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> likes;
  final List<String> dislikes;
  final String overview;
  final String inLove;
  final String atWork;
  final List<int> bestMatches;
}

const zodiacSigns = <ZodiacSign>[
  ZodiacSign(
    index: 0,
    name: 'Aries',
    glyph: '\u2648\uFE0E',
    symbolName: 'The Ram',
    dates: 'Mar 21 – Apr 19',
    startMonth: 3,
    startDay: 21,
    endMonth: 4,
    endDay: 19,
    element: ZElement.fire,
    modality: 'Cardinal',
    planet: 'Mars',
    luckyDay: 'Tuesday',
    luckyColors: ['Red', 'Scarlet', 'Gold'],
    luckyNumbers: [1, 9, 17, 27],
    traits: ['bold', 'driven', 'fearless', 'spirited', 'direct', 'energetic'],
    strengths: [
      'Natural courage',
      'Quick decision-making',
      'Contagious enthusiasm',
      'Honest and direct',
      'Born to lead',
    ],
    weaknesses: [
      'Impatient with delays',
      'Quick to anger',
      'Acts before thinking',
      'Loses interest easily',
    ],
    likes: [
      'Being first',
      'Competitive sports',
      'Fresh challenges',
      'Spontaneous adventures',
    ],
    dislikes: [
      'Waiting in line',
      'Being told no',
      'Slow routines',
      'Passive people',
    ],
    overview:
        'Aries opens the zodiac wheel, and it shows. As the first sign, the Ram carries the raw spark of new beginnings: a burst of energy that wants to move, try, and win. Ruled by Mars, Aries meets life head-on, preferring action over endless discussion and courage over caution. When something needs to get started, an Aries is usually already halfway there.\n\n'
        'Beneath the confident exterior lives a surprisingly open heart. Aries people are honest to a fault, quick to forgive, and fiercely loyal to the people they love. Their challenge is patience: learning that not every battle needs fighting and that the slow road sometimes leads somewhere better. When the Ram channels its fire with a little focus, there is almost nothing it cannot achieve.',
    inLove:
        'In love, Aries is a passionate pursuer who enjoys the thrill of the chase. They fall fast, say what they feel, and pour huge energy into making a partner feel wanted. Grand gestures and spontaneous plans come naturally. An Aries needs a partner who can keep up, match their honesty, and give them room to be independent. Boredom is the real enemy here, so playful competition, shared adventures, and a little healthy teasing keep the spark burning bright for years.',
    atWork:
        'At work, Aries is the starter of projects and the first to volunteer for a challenge. They thrive in fast-paced roles with clear goals, room to lead, and visible results. Entrepreneurship, sales, sports, emergency services, and any field that rewards initiative suit them well. Routine and micromanagement drain their spark quickly. The best Aries professionals learn to pair their momentum with patient teammates who handle the details, turning bold ideas into lasting success.',
    bestMatches: [4, 8, 2],
  ),
  ZodiacSign(
    index: 1,
    name: 'Taurus',
    glyph: '\u2649\uFE0E',
    symbolName: 'The Bull',
    dates: 'Apr 20 – May 20',
    startMonth: 4,
    startDay: 20,
    endMonth: 5,
    endDay: 20,
    element: ZElement.earth,
    modality: 'Fixed',
    planet: 'Venus',
    luckyDay: 'Friday',
    luckyColors: ['Green', 'Pink', 'Cream'],
    luckyNumbers: [2, 6, 15, 24],
    traits: ['steady', 'patient', 'loyal', 'grounded', 'sensual', 'reliable'],
    strengths: [
      'Unshakable reliability',
      'Patient persistence',
      'Practical wisdom',
      'Deep loyalty',
      'An eye for beauty',
    ],
    weaknesses: [
      'Stubborn streak',
      'Resistant to change',
      'Possessive at times',
      'Overindulgent',
    ],
    likes: [
      'Good food',
      'Comfortable spaces',
      'Nature walks',
      'Quality craftsmanship',
    ],
    dislikes: [
      'Sudden changes',
      'Being rushed',
      'Cheap imitations',
      'Uncertainty',
    ],
    overview:
        'Taurus is the steady heartbeat of the zodiac. Ruled by Venus, the Bull appreciates life through the senses: a delicious meal, soft fabrics, a beautiful song, a quiet garden in bloom. This is a sign that builds slowly and builds to last, choosing comfort, security, and real substance over passing trends.\n\n'
        'People often rely on Taurus because they are exactly who they say they are. Once a Taurus commits to a goal, a friendship, or a plan, they follow through with remarkable patience. The flip side is a famous stubborn streak and a reluctance to leave familiar ground. Growth comes when the Bull learns that change can also be a source of comfort, opening the door to new pleasures they never expected to enjoy.',
    inLove:
        'Taurus loves slowly, deeply, and for keeps. They may take their time before opening up, but once they do, they are devoted, affectionate, and wonderfully attentive partners. Romance for a Taurus is tactile and sincere: home-cooked dinners, long hugs, thoughtful gifts, and quiet evenings together. They value trust above all and need a partner who offers consistency. Jealousy can appear when they feel insecure, so steady reassurance helps their generous heart feel safe.',
    atWork:
        'Taurus brings a calm, dependable energy to any workplace. They excel at long-term projects that reward patience, quality, and careful management of resources. Finance, design, culinary arts, real estate, agriculture, and crafts are natural fits. A Taurus prefers stability, clear expectations, and a pleasant working environment. They may resist sudden restructuring, but their persistence means that whatever they build tends to stand the test of time, earning them steady respect from colleagues.',
    bestMatches: [5, 9, 3],
  ),
  ZodiacSign(
    index: 2,
    name: 'Gemini',
    glyph: '\u264A\uFE0E',
    symbolName: 'The Twins',
    dates: 'May 21 – Jun 20',
    startMonth: 5,
    startDay: 21,
    endMonth: 6,
    endDay: 20,
    element: ZElement.air,
    modality: 'Mutable',
    planet: 'Mercury',
    luckyDay: 'Wednesday',
    luckyColors: ['Yellow', 'Light Green', 'Silver'],
    luckyNumbers: [3, 5, 14, 23],
    traits: ['curious', 'witty', 'adaptable', 'lively', 'clever', 'sociable'],
    strengths: [
      'Quick wit',
      'Endless curiosity',
      'Gift for conversation',
      'Highly adaptable',
      'Youthful energy',
    ],
    weaknesses: [
      'Easily distracted',
      'Indecisive',
      'Restless',
      'Inconsistent follow-through',
    ],
    likes: [
      'Learning new things',
      'Lively conversation',
      'Short trips',
      'Books and podcasts',
    ],
    dislikes: [
      'Repetition',
      'Being alone too long',
      'Rigid rules',
      'Dull small talk',
    ],
    overview:
        'Gemini is the messenger of the zodiac, a sign that lives for ideas, words, and connection. Ruled by quick-thinking Mercury, the Twins seem to carry two minds at once, able to see every side of a story and talk about all of them with charm. Curiosity is their fuel, and there is always another book, place, or person waiting to be explored.\n\n'
        'Geminis bring a sparkle to any room, turning ordinary moments into lively exchanges. Their adaptability makes them wonderful problem-solvers and easy companions. The challenge for the Twins is focus: with so many interests competing for attention, it can be hard to finish what they start. When Gemini learns to pair its brilliant mind with a little discipline, its ideas can genuinely change the conversation.',
    inLove:
        'For Gemini, attraction starts in the mind. A clever text, a surprising opinion, or a conversation that lasts until dawn is the fastest way to their heart. They want a partner who is also a best friend, someone playful, open-minded, and endlessly interesting. Variety keeps them engaged, so new experiences shared together matter a lot. Geminis can seem fickle, but when they feel truly stimulated and free, they become affectionate, funny, and loyal companions.',
    atWork:
        'Gemini shines in roles that involve communication, variety, and quick thinking. Journalism, marketing, teaching, sales, writing, and media all suit their talents. They are excellent networkers and natural multitaskers who can juggle several projects at once. Repetitive tasks and isolated work wear them down quickly. The most successful Geminis set clear priorities and deadlines for themselves, turning their brilliant flow of ideas into finished work that impresses everyone around them.',
    bestMatches: [6, 10, 0],
  ),
  ZodiacSign(
    index: 3,
    name: 'Cancer',
    glyph: '\u264B\uFE0E',
    symbolName: 'The Crab',
    dates: 'Jun 21 – Jul 22',
    startMonth: 6,
    startDay: 21,
    endMonth: 7,
    endDay: 22,
    element: ZElement.water,
    modality: 'Cardinal',
    planet: 'Moon',
    luckyDay: 'Monday',
    luckyColors: ['Silver', 'White', 'Sea Blue'],
    luckyNumbers: [2, 7, 11, 20],
    traits: [
      'nurturing',
      'intuitive',
      'protective',
      'tender',
      'devoted',
      'imaginative',
    ],
    strengths: [
      'Deep empathy',
      'Fierce loyalty',
      'Strong intuition',
      'Caring nature',
      'Excellent memory',
    ],
    weaknesses: [
      'Moody at times',
      'Overly sensitive',
      'Holds on to the past',
      'Avoids confrontation',
    ],
    likes: [
      'Home comforts',
      'Family gatherings',
      'Cooking for others',
      'Old photographs',
    ],
    dislikes: [
      'Harsh criticism',
      'Strangers prying',
      'Feeling unappreciated',
      'Cold attitudes',
    ],
    overview:
        'Cancer is the caretaker of the zodiac, guided by the ever-changing Moon. The Crab carries its home wherever it goes, creating a sense of belonging for everyone lucky enough to be welcomed inside. Emotional intelligence is Cancer\'s superpower: they sense what others feel before a word is spoken and respond with remarkable warmth.\n\n'
        'Like the crab\'s shell, Cancer can appear guarded at first, protecting a soft and sensitive interior. Once trust is earned, however, there is no friend more devoted or family member more caring. Their moods may rise and fall with the lunar tides, and old memories can hold a strong grip. Cancer grows strongest when it learns to nurture itself as generously as it nurtures everyone else.',
    inLove:
        'Cancer loves with the whole heart and seeks a relationship that feels like home. They show affection by caring for a partner: cooking favorite meals, remembering small details, and creating a cozy, safe space together. Emotional security is essential, so they need a partner who is patient, sincere, and willing to talk about feelings. Once they feel safe, Cancers are among the most romantic, protective, and loyal partners in the entire zodiac.',
    atWork:
        'At work, Cancer is the colleague who notices when someone is struggling and quietly helps. They excel in roles where care and intuition matter: healthcare, teaching, counseling, hospitality, human resources, and anything connected to home or food. Cancers are also shrewd with resources and protective of their teams. They work best in supportive environments where their contributions are recognized, and they often become the trusted heart that holds a team together.',
    bestMatches: [7, 11, 1],
  ),
  ZodiacSign(
    index: 4,
    name: 'Leo',
    glyph: '\u264C\uFE0E',
    symbolName: 'The Lion',
    dates: 'Jul 23 – Aug 22',
    startMonth: 7,
    startDay: 23,
    endMonth: 8,
    endDay: 22,
    element: ZElement.fire,
    modality: 'Fixed',
    planet: 'Sun',
    luckyDay: 'Sunday',
    luckyColors: ['Gold', 'Orange', 'Royal Purple'],
    luckyNumbers: [1, 4, 10, 19],
    traits: [
      'radiant',
      'generous',
      'confident',
      'warm',
      'dramatic',
      'loyal',
    ],
    strengths: [
      'Magnetic charisma',
      'Big-hearted generosity',
      'Creative flair',
      'Unwavering loyalty',
      'Natural confidence',
    ],
    weaknesses: [
      'Craves attention',
      'Prideful',
      'Stubborn',
      'Sensitive to criticism',
    ],
    likes: [
      'Being appreciated',
      'Theater and music',
      'Luxury treats',
      'Celebrations',
    ],
    dislikes: [
      'Being ignored',
      'Harsh honesty without kindness',
      'Dull routines',
      'Playing second fiddle',
    ],
    overview:
        'Leo is ruled by the Sun, and like the Sun, the Lion lights up everything around it. Warm, expressive, and creative, Leos bring color and celebration to life. They have a natural flair for performance and leadership, and people instinctively gather around their confident glow.\n\n'
        'Behind the roar lives a big, generous heart. Leos love to make others feel special and will defend their friends with fierce loyalty. They do crave appreciation, and a lack of recognition can hurt their pride more than they admit. The Lion\'s greatest growth comes from realizing that true confidence does not depend on applause. When Leo shines simply because it is its nature to shine, it inspires everyone nearby to do the same.',
    inLove:
        'Leo loves in a big, cinematic way. They enjoy romance with all the trimmings: surprise dates, heartfelt compliments, and public displays of affection. Generous and protective, a Leo makes a partner feel like royalty, and they hope to be adored in return. Loyalty and admiration matter deeply to them. A partner who celebrates their achievements and shares their zest for fun will find the Lion to be an affectionate, playful, and wholehearted companion.',
    atWork:
        'Leo thrives in the spotlight and naturally rises to leadership roles. They excel in creative industries, entertainment, management, public relations, and any job where charisma and vision matter. Leos motivate teams with enthusiasm and set ambitious standards. They need recognition for their efforts and may lose motivation in roles that keep them invisible. When a Leo learns to share credit generously, they become the kind of leader people remember for years.',
    bestMatches: [0, 8, 6],
  ),
  ZodiacSign(
    index: 5,
    name: 'Virgo',
    glyph: '\u264D\uFE0E',
    symbolName: 'The Maiden',
    dates: 'Aug 23 – Sep 22',
    startMonth: 8,
    startDay: 23,
    endMonth: 9,
    endDay: 22,
    element: ZElement.earth,
    modality: 'Mutable',
    planet: 'Mercury',
    luckyDay: 'Wednesday',
    luckyColors: ['Navy Blue', 'Beige', 'Forest Green'],
    luckyNumbers: [5, 14, 23, 32],
    traits: [
      'thoughtful',
      'precise',
      'helpful',
      'modest',
      'analytical',
      'diligent',
    ],
    strengths: [
      'Attention to detail',
      'Practical problem-solving',
      'Strong work ethic',
      'Reliable support',
      'Sharp analysis',
    ],
    weaknesses: [
      'Overly critical',
      'Prone to worry',
      'Perfectionist',
      'Hard on themselves',
    ],
    likes: [
      'Organized spaces',
      'Healthy routines',
      'Useful skills',
      'Thoughtful details',
    ],
    dislikes: [
      'Sloppiness',
      'Chaos',
      'Being rushed into decisions',
      'Wasted effort',
    ],
    overview:
        'Virgo is the craftsperson of the zodiac, a sign devoted to doing things well. Ruled by Mercury, the Maiden pairs a sharp, analytical mind with a deeply practical heart. Virgos notice what others miss and are happiest when they can improve something, whether that is a process, a recipe, or the life of someone they care about.\n\n'
        'Although they may seem reserved, Virgos express love through acts of service and quiet reliability. Their high standards make them excellent at what they do, but those same standards can turn into self-criticism and worry. The Maiden\'s path to balance lies in accepting that imperfection is part of being human. When Virgo extends to itself the kindness it so freely gives to others, it finds real peace.',
    inLove:
        'Virgo shows love through thoughtful actions rather than flashy declarations. They remember your favorite tea, fix what is broken, and quietly make life smoother. They tend to be cautious at first, taking time to build trust before revealing their tender side. A Virgo values honesty, intelligence, and dependability in a partner. Patience and reassurance help them relax, and once they do, they become devoted, attentive, and surprisingly sweet companions.',
    atWork:
        'Virgo is the colleague everyone trusts to get the details right. They thrive in roles requiring precision, analysis, and organization: healthcare, research, editing, accounting, data, and quality control. Virgos are efficient, humble, and dedicated, often working behind the scenes to make sure everything runs smoothly. They do best with clear systems and reasonable deadlines. Learning to delegate and accept good enough is the key to avoiding burnout and enjoying their well-earned success.',
    bestMatches: [1, 9, 3],
  ),
  ZodiacSign(
    index: 6,
    name: 'Libra',
    glyph: '\u264E\uFE0E',
    symbolName: 'The Scales',
    dates: 'Sep 23 – Oct 22',
    startMonth: 9,
    startDay: 23,
    endMonth: 10,
    endDay: 22,
    element: ZElement.air,
    modality: 'Cardinal',
    planet: 'Venus',
    luckyDay: 'Friday',
    luckyColors: ['Pastel Blue', 'Pink', 'Lavender'],
    luckyNumbers: [6, 15, 24, 33],
    traits: [
      'charming',
      'diplomatic',
      'graceful',
      'fair',
      'sociable',
      'romantic',
    ],
    strengths: [
      'Natural diplomacy',
      'Refined taste',
      'Strong sense of fairness',
      'Easy charm',
      'Great listener',
    ],
    weaknesses: [
      'Indecisive',
      'Avoids conflict',
      'People-pleasing',
      'Self-doubt',
    ],
    likes: [
      'Art and beauty',
      'Harmonious spaces',
      'Thoughtful conversation',
      'Shared experiences',
    ],
    dislikes: [
      'Injustice',
      'Rudeness',
      'Loud arguments',
      'Being alone too long',
    ],
    overview:
        'Libra, symbolized by the Scales, is the zodiac\'s seeker of balance, beauty, and harmony. Ruled by Venus, Librans have a natural sense of style and a gift for making people feel at ease. They are the diplomats who can calm a tense room and find common ground where others see only differences.\n\n'
        'Fairness matters deeply to Libra, and they will stand up for what is right with quiet conviction. Their desire to keep the peace, however, can lead to indecision or to putting their own needs last. Libra\'s growth comes from realizing that true harmony includes their own voice. When the Scales learn to choose with confidence, they become powerful advocates for beauty and justice in the world.',
    inLove:
        'Libra is a true romantic who believes in partnership. They love courtship, candlelit dinners, and meaningful conversations, and they put real care into making a relationship feel balanced. A Libra wants a partner who is kind, thoughtful, and willing to share decisions. Harsh conflict unsettles them, so gentle communication works best. When they feel cherished and respected, Librans are attentive, affectionate partners who make love feel graceful and easy.',
    atWork:
        'Libra excels wherever people skills and good taste are needed. Law, design, diplomacy, mediation, fashion, the arts, and client relations all suit their talents. They are cooperative team players who can bring rival colleagues together and present ideas beautifully. Libras work best in pleasant, respectful environments and may struggle with constant pressure to make fast decisions alone. Partnering with decisive colleagues helps their elegant ideas shine.',
    bestMatches: [2, 10, 4],
  ),
  ZodiacSign(
    index: 7,
    name: 'Scorpio',
    glyph: '\u264F\uFE0E',
    symbolName: 'The Scorpion',
    dates: 'Oct 23 – Nov 21',
    startMonth: 10,
    startDay: 23,
    endMonth: 11,
    endDay: 21,
    element: ZElement.water,
    modality: 'Fixed',
    planet: 'Pluto',
    luckyDay: 'Tuesday',
    luckyColors: ['Deep Red', 'Black', 'Maroon'],
    luckyNumbers: [8, 11, 18, 22],
    traits: [
      'intense',
      'passionate',
      'perceptive',
      'determined',
      'magnetic',
      'resilient',
    ],
    strengths: [
      'Unbreakable determination',
      'Emotional depth',
      'Sharp intuition',
      'Fierce loyalty',
      'Power to transform',
    ],
    weaknesses: [
      'Jealous at times',
      'Secretive',
      'Holds grudges',
      'All-or-nothing thinking',
    ],
    likes: [
      'Deep conversations',
      'Mysteries',
      'Honesty',
      'Meaningful bonds',
    ],
    dislikes: [
      'Superficiality',
      'Betrayal',
      'Being exposed',
      'Half-hearted effort',
    ],
    overview:
        'Scorpio is the zodiac\'s most intense and transformative sign. Ruled by Pluto, planet of rebirth, the Scorpion is drawn to what lies beneath the surface. They want truth, depth, and real connection, and they have little patience for small talk or pretense. Scorpios are perceptive enough to read a room in seconds and determined enough to reach almost any goal.\n\n'
        'Their emotions run deep, though they are often carefully guarded. Once a Scorpio trusts you, their loyalty is total and their support unwavering. The shadow side can show up as jealousy or difficulty letting go of old hurts. Scorpio\'s greatest gift is its ability to transform: to rise from every challenge stronger, wiser, and more powerful than before.',
    inLove:
        'Scorpio loves with breathtaking intensity. They are not interested in casual flings; they want a soul-deep bond built on trust, honesty, and passion. A Scorpio partner is protective, devoted, and fascinating, always eager to understand you completely. Because they give so much, betrayal cuts them deeply, and trust can take time to build. A partner who is open, faithful, and unafraid of emotional depth will find their love truly transformative.',
    atWork:
        'Scorpio brings focus, strategy, and determination to any career. They excel in roles that involve investigation, research, psychology, finance, medicine, or crisis management, anywhere depth and resilience matter. Scorpios work best with autonomy and real responsibility. They notice hidden motives and can turn around situations others have given up on. Their quiet intensity often earns them influence, and when they commit to a mission, they rarely stop before it is accomplished.',
    bestMatches: [3, 11, 9],
  ),
  ZodiacSign(
    index: 8,
    name: 'Sagittarius',
    glyph: '\u2650\uFE0E',
    symbolName: 'The Archer',
    dates: 'Nov 22 – Dec 21',
    startMonth: 11,
    startDay: 22,
    endMonth: 12,
    endDay: 21,
    element: ZElement.fire,
    modality: 'Mutable',
    planet: 'Jupiter',
    luckyDay: 'Thursday',
    luckyColors: ['Purple', 'Turquoise', 'Indigo'],
    luckyNumbers: [3, 9, 12, 21],
    traits: [
      'adventurous',
      'optimistic',
      'free-spirited',
      'honest',
      'jovial',
      'open-minded',
    ],
    strengths: [
      'Boundless optimism',
      'Love of learning',
      'Great sense of humor',
      'Generous spirit',
      'Honest perspective',
    ],
    weaknesses: [
      'Restless',
      'Overpromises',
      'Tactless honesty',
      'Dislikes commitment',
    ],
    likes: [
      'Travel',
      'Philosophy',
      'Outdoor adventures',
      'Meeting new people',
    ],
    dislikes: [
      'Feeling trapped',
      'Petty details',
      'Narrow minds',
      'Clingy behavior',
    ],
    overview:
        'Sagittarius is the explorer of the zodiac. Ruled by expansive Jupiter, the Archer aims its arrow at far horizons, always seeking new places, ideas, and experiences. Sagittarians are optimistic, funny, and refreshingly honest, carrying a sense of adventure that turns ordinary days into stories worth telling.\n\n'
        'Freedom is essential to the Archer\'s happiness. They grow by learning, traveling, and questioning, and they love to share their discoveries with anyone who will listen. Their blunt honesty and restless spirit can occasionally ruffle feathers, but there is never malice behind it. When Sagittarius learns to balance its wanderlust with a little follow-through, its wisdom and good humor become a gift to everyone around it.',
    inLove:
        'Sagittarius wants a partner who is also a fellow traveler, someone ready for spontaneous road trips, big conversations, and lots of laughter. They are warm, generous, and fun-loving in relationships but need space to remain themselves. Possessiveness pushes them away, while trust and shared adventures draw them closer. When a Sagittarius finds a partner who supports their freedom and curiosity, they commit with surprising loyalty and joy.',
    atWork:
        'Sagittarius thrives in careers that offer variety, growth, and a sense of meaning. Travel, education, publishing, law, outdoor work, and international business suit them well. Their enthusiasm is infectious, and they are often the visionaries who inspire teams with big-picture thinking. They struggle with repetitive tasks and rigid hierarchies. When a Sagittarius finds work that feels like an adventure, they bring unstoppable energy and optimism to it.',
    bestMatches: [0, 4, 10],
  ),
  ZodiacSign(
    index: 9,
    name: 'Capricorn',
    glyph: '\u2651\uFE0E',
    symbolName: 'The Sea-Goat',
    dates: 'Dec 22 – Jan 19',
    startMonth: 12,
    startDay: 22,
    endMonth: 1,
    endDay: 19,
    element: ZElement.earth,
    modality: 'Cardinal',
    planet: 'Saturn',
    luckyDay: 'Saturday',
    luckyColors: ['Charcoal', 'Brown', 'Dark Green'],
    luckyNumbers: [4, 8, 13, 22],
    traits: [
      'ambitious',
      'disciplined',
      'responsible',
      'patient',
      'practical',
      'wise',
    ],
    strengths: [
      'Strong ambition',
      'Self-discipline',
      'Dependable leadership',
      'Long-term vision',
      'Dry sense of humor',
    ],
    weaknesses: [
      'Workaholic tendencies',
      'Overly serious',
      'Pessimistic at times',
      'Reluctant to show feelings',
    ],
    likes: [
      'Clear goals',
      'Tradition',
      'Quality over quantity',
      'Quiet achievements',
    ],
    dislikes: [
      'Laziness',
      'Wasted time',
      'Unrealistic plans',
      'Public displays of emotion',
    ],
    overview:
        'Capricorn is the zodiac\'s master builder. Ruled by Saturn, planet of structure and time, the Sea-Goat climbs steadily toward its goals, one sure-footed step after another. Capricorns are disciplined, responsible, and remarkably patient, willing to work today for rewards that may take years to arrive.\n\n'
        'Though they can appear serious, Capricorns often hide a dry, clever humor and a deeply caring heart. They show love by providing stability and keeping promises. Their challenge is to remember that life is more than achievements: rest, play, and vulnerability matter too. Interestingly, many Capricorns seem to grow younger and lighter with age, as their hard work pays off and they finally give themselves permission to enjoy the view from the summit.',
    inLove:
        'Capricorn approaches love with sincerity and long-term intentions. They may be reserved at first and take time to trust, but once committed, they are steadfast, protective, and quietly devoted. A Capricorn shows affection through reliability: showing up, planning a future, and supporting a partner\'s goals. They value maturity, loyalty, and ambition. Patient partners discover a warm, playful side behind the composed exterior that only the closest people get to see.',
    atWork:
        'Capricorn is a natural executive. They excel in management, finance, engineering, law, government, and any field with clear paths to advancement. Organized and strategic, they set long-term goals and reach them through consistent effort. Colleagues trust their judgment and steady presence. The main risk for Capricorn is overwork, so building in time for rest is essential. With balance, their professional achievements can be truly remarkable and lasting.',
    bestMatches: [1, 5, 7],
  ),
  ZodiacSign(
    index: 10,
    name: 'Aquarius',
    glyph: '\u2652\uFE0E',
    symbolName: 'The Water Bearer',
    dates: 'Jan 20 – Feb 18',
    startMonth: 1,
    startDay: 20,
    endMonth: 2,
    endDay: 18,
    element: ZElement.air,
    modality: 'Fixed',
    planet: 'Uranus',
    luckyDay: 'Saturday',
    luckyColors: ['Electric Blue', 'Turquoise', 'Silver'],
    luckyNumbers: [4, 7, 11, 22],
    traits: [
      'inventive',
      'independent',
      'visionary',
      'humane',
      'original',
      'quirky',
    ],
    strengths: [
      'Original thinking',
      'Humanitarian spirit',
      'Loyal friendship',
      'Open mind',
      'Future-focused vision',
    ],
    weaknesses: [
      'Emotionally detached',
      'Unpredictable',
      'Stubborn about ideas',
      'Rebellious for its own sake',
    ],
    likes: [
      'New technology',
      'Social causes',
      'Intellectual debates',
      'Unusual hobbies',
    ],
    dislikes: [
      'Conformity',
      'Empty promises',
      'Limitations',
      'Dull routines',
    ],
    overview:
        'Aquarius is the visionary of the zodiac. Ruled by Uranus, planet of innovation and surprise, the Water Bearer pours fresh ideas onto the world. Aquarians think differently, often seeing possibilities years before everyone else does. They are independent, original, and driven by a genuine desire to make life better for people everywhere.\n\n'
        'Though they care deeply about humanity, Aquarians can seem emotionally cool, preferring to process feelings through the mind. They value friendship enormously and treat friends like chosen family. Their stubborn independence and love of being unconventional can make them hard to pin down. When Aquarius connects its brilliant ideas with heartfelt warmth, it becomes a true agent of positive change.',
    inLove:
        'Aquarius looks for a partner who is first and foremost a friend. Intellectual connection, shared values, and plenty of personal freedom matter more to them than traditional romance. They are loyal, honest, and full of surprises, often expressing love in unique and quirky ways. Emotional intensity can make them retreat, so patient, open communication works best. With the right person, Aquarius builds a partnership that feels both unconventional and deeply sincere.',
    atWork:
        'Aquarius thrives in roles that reward innovation and independent thinking. Technology, science, engineering, nonprofit work, research, and social activism are natural fits. They bring forward-looking ideas, solve problems creatively, and challenge outdated systems. Rigid rules and strict hierarchies frustrate them. Given freedom and a meaningful mission, Aquarians can become the inventors and reformers who shape how teams and communities work in the future.',
    bestMatches: [2, 6, 8],
  ),
  ZodiacSign(
    index: 11,
    name: 'Pisces',
    glyph: '\u2653\uFE0E',
    symbolName: 'The Fish',
    dates: 'Feb 19 – Mar 20',
    startMonth: 2,
    startDay: 19,
    endMonth: 3,
    endDay: 20,
    element: ZElement.water,
    modality: 'Mutable',
    planet: 'Neptune',
    luckyDay: 'Thursday',
    luckyColors: ['Sea Green', 'Lavender', 'Aqua'],
    luckyNumbers: [3, 7, 12, 16],
    traits: [
      'dreamy',
      'compassionate',
      'artistic',
      'gentle',
      'intuitive',
      'empathetic',
    ],
    strengths: [
      'Boundless compassion',
      'Rich imagination',
      'Artistic talent',
      'Deep intuition',
      'Gentle wisdom',
    ],
    weaknesses: [
      'Escapist tendencies',
      'Overly trusting',
      'Easily overwhelmed',
      'Difficulty with boundaries',
    ],
    likes: [
      'Music and art',
      'Daydreaming',
      'Being near water',
      'Spiritual reflection',
    ],
    dislikes: [
      'Cruelty',
      'Harsh criticism',
      'Strict schedules',
      'Cynicism',
    ],
    overview:
        'Pisces is the final sign of the zodiac and carries a little of every sign that came before it. Ruled by dreamy Neptune, the Fish swims between the real world and the world of imagination with ease. Pisceans are compassionate, intuitive, and deeply creative, often sensing emotions and atmospheres that others completely overlook.\n\n'
        'Their open hearts make them wonderful friends, healers, and artists. Because they absorb so much from their surroundings, they can sometimes feel overwhelmed and need time alone to recharge. Learning healthy boundaries is a lifelong lesson for Pisces. When the Fish trusts its intuition while keeping one fin on solid ground, it can turn its dreams into beautiful, meaningful reality.',
    inLove:
        'Pisces is the zodiac\'s ultimate romantic. They dream of soulmate connections and love with tenderness, imagination, and endless empathy. A Pisces partner remembers how you felt, not just what you said, and offers comfort without being asked. They need gentleness, emotional honesty, and a partner who respects their sensitivity. With someone kind and steady, Pisces creates a love story that feels almost magical.',
    atWork:
        'Pisces flourishes in work that allows creativity and compassion to flow. Art, music, film, writing, healing professions, counseling, and charitable work are natural fits. They bring imagination, empathy, and intuitive insight to any team. Harsh competition and rigid structure can drain their energy. With supportive colleagues and some gentle organization, Pisces can produce inspired work that touches people on a deeply emotional level.',
    bestMatches: [3, 7, 1],
  ),
];

/// Sign for a birthday.
ZodiacSign signForDate(DateTime d) {
  final md = d.month * 100 + d.day;
  for (final s in zodiacSigns) {
    final start = s.startMonth * 100 + s.startDay;
    final end = s.endMonth * 100 + s.endDay;
    if (start <= end) {
      if (md >= start && md <= end) return s;
    } else {
      // Wraps the year end (Capricorn).
      if (md >= start || md <= end) return s;
    }
  }
  return zodiacSigns[9];
}
