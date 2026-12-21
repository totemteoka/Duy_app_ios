// Static compatibility content (pure Dart).

import 'signs.dart';

int _elementKey(ZElement a, ZElement b) {
  final x = a.index <= b.index ? a.index : b.index;
  final y = a.index <= b.index ? b.index : a.index;
  return x * 4 + y;
}

// ZElement order: fire(0), earth(1), air(2), water(3).
const Map<int, int> _elementScores = {
  0: 82, // fire + fire
  1: 55, // fire + earth
  2: 90, // fire + air
  3: 45, // fire + water
  5: 84, // earth + earth
  6: 45, // earth + air
  7: 92, // earth + water
  10: 80, // air + air
  11: 55, // air + water
  15: 86, // water + water
};

const Map<int, String> _elementTexts = {
  0: 'Two fire signs create a blaze of energy, enthusiasm, and passion. Life together rarely feels dull, as both partners love action, adventure, and bold plans. The key is taking turns in the spotlight so the flames warm rather than scorch.',
  1: 'Fire brings spark and courage while earth offers patience and a steady foundation. Fire can help earth take exciting risks, and earth can help fire turn big dreams into something real. Success depends on respecting each other\'s very different pace.',
  2: 'Air feeds fire, and this pairing is naturally lively and inspiring. Ideas flow freely, conversations sparkle, and both partners encourage each other to grow. Just remember to slow down now and then to nurture the emotional side of the bond.',
  3: 'Fire and water can create steam: intense, passionate, and sometimes overwhelming. Fire brings boldness and excitement, while water brings depth and sensitivity. With gentleness and patience, each can teach the other something truly valuable.',
  5: 'Two earth signs build something solid, practical, and deeply reliable. Shared values, loyalty, and steady routines create a comfortable life together. The only risk is getting stuck in a rut, so plan some fresh experiences to keep things growing.',
  6: 'Earth seeks stability while air seeks freedom and new ideas, so this pairing takes conscious effort. Earth can ground air\'s scattered thoughts, and air can open earth to fresh perspectives. Clear communication turns differences into strengths.',
  7: 'Earth and water nourish each other beautifully. Earth provides security and structure, while water brings emotional depth and intuition. Together they can create a caring, lasting bond that feels like a safe and fertile garden.',
  10: 'Two air signs share a meeting of minds. Conversation is endless, ideas multiply, and both partners value freedom and friendship. To deepen the connection, they will need to step out of their heads and into their hearts from time to time.',
  11: 'Air thinks while water feels, so these partners often experience the world very differently. Air offers perspective and lightness, while water offers empathy and depth. With patience, logic and emotion can learn to dance together.',
  15: 'Two water signs share an intuitive, almost wordless understanding. Emotional depth, compassion, and tenderness flow easily between them. They must take care not to drown in shared moods and should keep each other gently anchored in reality.',
};

/// Base compatibility 0..100 for an element pair (order independent).
int elementBaseScore(ZElement a, ZElement b) =>
    _elementScores[_elementKey(a, b)] ?? 60;

/// Short paragraph about how two elements combine (order independent).
String elementPairText(ZElement a, ZElement b) =>
    _elementTexts[_elementKey(a, b)] ?? '';

String _pairKey(int a, int b) => a <= b ? '$a-$b' : '$b-$a';

/// (title, text) for every pair of signs, keyed 'i-j' with i <= j.
const Map<String, (String, String)> _pairs = {
  // Aries
  '0-0': (
    'Double Fire',
    'Two Aries together create pure, unstoppable momentum. You share the same appetite for adventure, competition, and quick decisions, so life never feels slow. The challenge is that both of you want to lead, and tempers can flare fast. When you learn to cheer each other on instead of racing each other, this becomes an exciting, energizing partnership full of laughter and bold plans.'
  ),
  '0-1': (
    'Spark and Stone',
    'Aries rushes ahead while Taurus prefers to take its time, which can create friction at first. Yet this pair has real potential: Aries brings excitement and courage, and Taurus offers comfort, loyalty, and staying power. Patience is the secret ingredient. If Aries slows down a little and Taurus embraces a few surprises, you can build something both thrilling and secure.'
  ),
  '0-2': (
    'Playful Adventure',
    'Aries and Gemini make a lively, fun-loving duo. Gemini\'s quick wit keeps Aries entertained, and Aries\' boldness pushes Gemini to act on its many ideas. Together you enjoy spontaneous outings, playful debates, and plenty of laughter. Neither of you likes boredom, so keep the novelty flowing. Just make sure there is room for deeper talks so the bond grows beyond pure fun.'
  ),
  '0-3': (
    'Fire Meets Tide',
    'Aries is direct and fiery, while Cancer is sensitive and protective, so this pair must learn each other\'s language. Aries can help Cancer feel brave, and Cancer can teach Aries the power of tenderness. Careless words may sting the Crab, so gentle honesty works best. With patience, this match blends courage and care into a surprisingly devoted bond.'
  ),
  '0-4': (
    'Passionate Spark',
    'This is one of the zodiac\'s most exciting pairings. Aries and Leo share fire, confidence, and a big appetite for life. Leo admires Aries\' courage, and Aries loves Leo\'s warmth and generosity. Romance feels dramatic and fun, with plenty of adventures to share. Pride is the only real obstacle, so remember to applaud each other often and let both of you shine.'
  ),
  '0-5': (
    'Bold Meets Careful',
    'Aries acts on instinct, while Virgo wants to analyze every detail first. This can lead to frustration, but also to great teamwork. Virgo helps Aries refine its ideas, and Aries helps Virgo stop overthinking and start living. Criticism and impatience are the danger zones. When you appreciate what the other brings, this match becomes practical, productive, and quietly affectionate.'
  ),
  '0-6': (
    'Magnetic Opposites',
    'As opposite signs, Aries and Libra share a powerful attraction. Aries brings passion and decisiveness, while Libra offers charm, grace, and diplomacy. Each has something the other secretly wants to learn. Aries can feel impatient with Libra\'s indecision, and Libra may find Aries too blunt. With mutual respect, you balance each other beautifully, like two halves of a whole.'
  ),
  '0-7': (
    'Intense Fire',
    'Aries and Scorpio are both ruled by Mars, so expect passion, strength, and intensity. Attraction can be electric, and neither of you backs down from a challenge. Power struggles are likely if trust is not built early. Aries must respect Scorpio\'s need for depth, and Scorpio must give Aries freedom. When aligned, you make a fearless, unstoppable team.'
  ),
  '0-8': (
    'Wild Adventure',
    'Aries and Sagittarius are natural adventure partners. You both love freedom, excitement, and trying new things, and your enthusiasm feeds off each other. Travel, sports, and spontaneous plans keep this connection bright. Honesty flows easily, sometimes a little too bluntly, but neither of you holds a grudge. This is a joyful, optimistic pairing with endless room to explore.'
  ),
  '0-9': (
    'Ambition Duo',
    'Aries and Capricorn are both driven, but in very different ways. Aries sprints, while Capricorn climbs steadily. Clashes over control and pace are possible, yet your shared ambition can be a powerful bond. Capricorn offers strategy and stability, while Aries brings energy and daring. When you set goals together and respect each other\'s style, few couples achieve more.'
  ),
  '0-10': (
    'Free Spirits',
    'Aries and Aquarius share a love of independence and originality. Aquarius brings brilliant ideas, and Aries brings the courage to act on them. This friendship-based connection feels exciting and refreshingly honest. Both of you need personal space, which makes the relationship easygoing. Just remember to show warmth openly, so the bond feels as heartfelt as it is inspiring.'
  ),
  '0-11': (
    'Dream and Drive',
    'Aries is bold and direct, while Pisces is gentle and dreamy, so this pairing mixes strength with softness. Aries can protect and energize Pisces, and Pisces can awaken Aries\' tender, imaginative side. Misunderstandings happen when Aries moves too fast or Pisces drifts away. Kindness and patience transform this unlikely match into something sweet and inspiring.'
  ),
  // Taurus
  '1-1': (
    'Steady Comfort',
    'Two Taurus partners create a haven of comfort, loyalty, and good taste. You both love fine food, cozy homes, and stability, so life together feels peaceful and secure. The challenge is stubbornness: when you disagree, neither likes to budge. Introduce new experiences now and then to avoid getting stuck. Otherwise, this is a deeply devoted and sensual match.'
  ),
  '1-2': (
    'Roots and Wings',
    'Taurus seeks stability while Gemini craves variety, so this pairing is a study in contrasts. Gemini brings fresh ideas and humor that lighten Taurus\' world, and Taurus provides a calm, grounding presence for restless Gemini. Frustration arises if Taurus feels unsettled or Gemini feels restricted. With flexibility and good humor, you can learn a lot from each other.'
  ),
  '1-3': (
    'Cozy Haven',
    'Taurus and Cancer are a beautiful match built on comfort, care, and devotion. Both of you value home, family, and emotional security, and you understand each other\'s need for reassurance. Taurus offers stability, while Cancer offers nurturing tenderness. Together you create a warm, safe nest. Just be mindful of moodiness and stubbornness during difficult moments.'
  ),
  '1-4': (
    'Royal Comfort',
    'Taurus and Leo share a love of luxury, loyalty, and the finer things in life. Leo brings warmth and flair, while Taurus provides steady devotion and sensual romance. Both are fixed signs, so stubbornness can lead to standoffs. Generous appreciation is the key: Leo needs admiration and Taurus needs security. When both are met, this match feels rich and lasting.'
  ),
  '1-5': (
    'Grounded Harmony',
    'Taurus and Virgo are a natural earth pairing, practical, loyal, and deeply compatible. You share a love of order, quality, and quiet routines, and you show affection through thoughtful actions. Virgo appreciates Taurus\' calm patience, while Taurus values Virgo\'s care and intelligence. Small criticisms can sting, so be gentle. This is a dependable bond that grows stronger over time.'
  ),
  '1-6': (
    'Venus Duo',
    'Both ruled by Venus, Taurus and Libra share a love of beauty, art, and romance. Dates are elegant and indulgent, and you both enjoy creating a lovely environment together. Differences appear in style: Taurus wants steady security, while Libra craves social variety and conversation. When you honor each other\'s needs, this match becomes graceful, loving, and charming.'
  ),
  '1-7': (
    'Magnetic Depth',
    'Taurus and Scorpio are opposite signs with a powerful, magnetic attraction. Both are loyal, determined, and deeply passionate. Taurus brings calm sensuality, while Scorpio adds emotional intensity. Possessiveness and stubbornness can create standoffs, since neither likes to give way. When trust is strong, this becomes one of the most devoted and enduring bonds in the zodiac.'
  ),
  '1-8': (
    'Home and Horizon',
    'Taurus loves the comfort of home, while Sagittarius dreams of the open road. This makes for a challenging but educational match. Sagittarius can introduce Taurus to new adventures, and Taurus can show Sagittarius the joy of slowing down. Compromise is essential. Plan trips with cozy places to stay, and you might find a delightful balance between roots and wanderlust.'
  ),
  '1-9': (
    'Solid Ground',
    'Taurus and Capricorn form one of the most stable pairings in the zodiac. Both value hard work, loyalty, and long-term security. Capricorn admires Taurus\' patience, and Taurus appreciates Capricorn\'s ambition. Together you can build a comfortable, successful life. Remember to make time for play and affection, so your partnership feels as warm as it is reliable.'
  ),
  '1-10': (
    'Tradition and Change',
    'Taurus values tradition and security, while Aquarius champions change and innovation. This pairing can feel puzzling at first, as you approach life from opposite directions. Yet both of you are loyal and determined. Aquarius can broaden Taurus\' perspective, and Taurus can help Aquarius ground its visions. Respect and open-mindedness make this unusual match work.'
  ),
  '1-11': (
    'Gentle Dream',
    'Taurus and Pisces make a soft, romantic, and nurturing pair. Taurus offers Pisces a safe harbor, and Pisces brings imagination and tenderness into Taurus\' practical world. You both love art, music, and quiet moments together. Taurus may need to be patient with Pisces\' changing moods, but the reward is a sweet, devoted connection full of dreamy affection.'
  ),
  // Gemini
  '2-2': (
    'Twin Sparks',
    'Two Geminis create a whirlwind of ideas, jokes, and conversation. You never run out of things to talk about, and life together feels like a constant adventure of the mind. The challenge is staying grounded: with so many plans, little may get finished. Build a few routines and make time for emotional depth, and this fun-loving pair can last.'
  ),
  '2-3': (
    'Heart and Mind',
    'Gemini lives in the world of ideas, while Cancer lives in the world of feelings. Gemini can help Cancer lighten up and laugh, and Cancer can teach Gemini the value of emotional closeness. Misunderstandings arise if Gemini seems flippant or Cancer feels neglected. Patience and sincere communication can turn this match into a caring, playful bond.'
  ),
  '2-4': (
    'Sunny Fun',
    'Gemini and Leo are a bright, social, and entertaining pair. Gemini\'s humor delights Leo, and Leo\'s warmth draws Gemini in. Parties, travel, and creative projects keep this connection lively. Leo wants loyalty and admiration, while Gemini wants variety and freedom, so balance matters. When Gemini offers sincere compliments and Leo gives space, the fun never ends.'
  ),
  '2-5': (
    'Mercury Minds',
    'Both ruled by Mercury, Gemini and Virgo share a love of learning, talking, and analyzing. Conversations are rich and stimulating. Yet Gemini is spontaneous and scattered, while Virgo prefers order and planning. Small irritations can pile up if not addressed. When you appreciate each other\'s strengths, Gemini\'s creativity and Virgo\'s precision make a clever, productive team.'
  ),
  '2-6': (
    'Breezy Romance',
    'Gemini and Libra are a delightful air pairing full of charm and conversation. You both enjoy social life, culture, and ideas, and you rarely run out of things to share. Libra brings romance and grace, while Gemini adds wit and curiosity. Decision-making may be slow, as you both like weighing options. Overall, this is a light, harmonious, and joyful match.'
  ),
  '2-7': (
    'Light and Shadow',
    'Gemini is light and curious, while Scorpio is intense and private. Scorpio may find Gemini too flighty, and Gemini may feel Scorpio is too serious. Yet the attraction can be fascinating: Gemini wants to solve Scorpio\'s mystery, and Scorpio is intrigued by Gemini\'s mind. Trust and honesty are essential. With them, this pairing can become surprisingly deep.'
  ),
  '2-8': (
    'Curious Explorers',
    'As opposite signs, Gemini and Sagittarius share a natural chemistry. Both are curious, adventurous, and love learning. Gemini focuses on details and conversation, while Sagittarius looks at the big picture. Together you enjoy travel, debate, and spontaneous fun. Commitment may feel tricky for both free spirits, but when you choose each other, the journey is endlessly exciting.'
  ),
  '2-9': (
    'Wit and Wisdom',
    'Gemini is playful and spontaneous, while Capricorn is serious and structured. At first you may seem like an odd couple, but you can complement each other well. Gemini helps Capricorn loosen up and laugh, and Capricorn helps Gemini focus and build. Patience is needed on both sides. Over time, this pairing can find a balance between youthful fun and mature wisdom.'
  ),
  '2-10': (
    'Brilliant Minds',
    'Gemini and Aquarius share a brilliant intellectual connection. Conversations jump from science to art to the future, and you both value freedom and friendship. Neither of you is clingy, which keeps the relationship light and inspiring. Emotional expression may take extra effort for both of you. When you share your hearts as easily as your thoughts, this bond feels unbeatable.'
  ),
  '2-11': (
    'Whimsical Dance',
    'Gemini and Pisces are both mutable and imaginative, so this pairing can feel creative and whimsical. Gemini brings ideas and humor, while Pisces offers empathy and dreams. Misunderstandings can happen because Gemini thinks while Pisces feels. Gemini should be gentle with Pisces\' emotions, and Pisces should express needs clearly. With care, this match is sweet and inspiring.'
  ),
  // Cancer
  '3-3': (
    'Heart to Heart',
    'Two Cancers share an instinctive emotional bond. You understand each other\'s need for security, tenderness, and home, and you take wonderful care of one another. Your nest will be cozy and full of love. The challenge is shared moodiness: if both of you retreat into your shells at once, distance can grow. Open communication keeps this nurturing match strong.'
  ),
  '3-4': (
    'Warm Embrace',
    'Cancer and Leo both have big, loving hearts. Leo offers protection and warmth, while Cancer provides nurturing devotion. Leo loves being cared for, and Cancer loves caring. The difference lies in expression: Leo wants public celebration, while Cancer prefers private intimacy. When you honor both styles, this pairing becomes affectionate, loyal, and deeply rewarding.'
  ),
  '3-5': (
    'Caring Partners',
    'Cancer and Virgo form a gentle, supportive match. Both are caring, reliable, and attentive to the needs of others. Virgo offers practical help, and Cancer brings emotional warmth. You enjoy quiet routines and a well-kept home. Virgo\'s criticism or Cancer\'s sensitivity can occasionally create tension, but kindness smooths things over. This is a tender and dependable bond.'
  ),
  '3-6': (
    'Gentle Balance',
    'Cancer and Libra both value harmony and partnership, yet they express love differently. Cancer seeks emotional depth and security, while Libra craves social connection and balance. Libra brings charm and lightness; Cancer brings warmth and nurturing. Avoiding conflict can leave issues unspoken. With honest conversations, this pairing can become graceful and caring.'
  ),
  '3-7': (
    'Soul Connection',
    'Cancer and Scorpio share a deep, intuitive water bond. You understand each other\'s emotions without words, and both value loyalty above all. Scorpio feels safe in Cancer\'s care, and Cancer feels protected by Scorpio\'s strength. Jealousy and moodiness can arise, but your devotion runs deep. This is one of the most emotionally powerful pairings in the zodiac.'
  ),
  '3-8': (
    'Hearth and Road',
    'Cancer loves home and closeness, while Sagittarius craves freedom and travel. This can be a challenging pairing, as your needs often pull in opposite directions. Sagittarius can help Cancer explore the world, and Cancer can give Sagittarius a warm place to return to. Patience and acceptance are essential. When balanced, this match offers both comfort and adventure.'
  ),
  '3-9': (
    'Home Builders',
    'As opposite signs, Cancer and Capricorn complement each other beautifully. Cancer brings emotional care and warmth, while Capricorn provides structure and security. Both value family and long-term commitment. Capricorn may need to show feelings more openly, and Cancer may need to respect Capricorn\'s focus on work. Together you can build a strong, loving home.'
  ),
  '3-10': (
    'Unusual Bond',
    'Cancer is emotional and home-loving, while Aquarius is independent and future-focused. This pairing can feel challenging, since Cancer craves closeness and Aquarius needs space. Yet both are deeply caring in their own ways: Cancer toward family, Aquarius toward humanity. With understanding and compromise, you can create an unusual but heartfelt connection.'
  ),
  '3-11': (
    'Dreamy Waters',
    'Cancer and Pisces are a beautiful water pairing full of empathy and romance. You understand each other\'s feelings intuitively, and both enjoy creating a gentle, loving world together. Cancer protects Pisces, and Pisces inspires Cancer\'s imagination. Be careful not to get lost in shared moods. Overall, this is one of the most tender matches in the zodiac.'
  ),
  // Leo
  '4-4': (
    'Double Spotlight',
    'Two Leos create a dazzling, warm, and dramatic partnership. You both love romance, celebration, and grand gestures, so life together feels like a festival. The challenge is sharing the spotlight. When both of you crave attention, pride can cause clashes. If you take turns admiring and supporting each other, this match becomes radiant, loyal, and joyful.'
  ),
  '4-5': (
    'Shine and Detail',
    'Leo is expressive and dramatic, while Virgo is modest and practical. Leo brings warmth and confidence, and Virgo offers careful support and thoughtful care. Virgo\'s critiques may wound Leo\'s pride, and Leo\'s flamboyance may overwhelm Virgo. Yet you can complement each other well. Leo helps Virgo shine, and Virgo helps Leo polish its dreams.'
  ),
  '4-6': (
    'Glamorous Pair',
    'Leo and Libra share a love of beauty, romance, and social life. Together you make a glamorous, charming couple who enjoy parties, art, and elegant dates. Libra adores Leo\'s warmth, and Leo appreciates Libra\'s grace and admiration. Libra\'s indecision may frustrate Leo, but overall this is a harmonious, affectionate pairing that brings out the best in both.'
  ),
  '4-7': (
    'Power Play',
    'Leo and Scorpio are both strong-willed, passionate, and loyal. The attraction is intense, but so is the potential for power struggles. Leo wants admiration, while Scorpio wants deep trust and emotional honesty. Neither likes to back down. When you respect each other\'s strength and share control, this match becomes a fiercely devoted and unforgettable bond.'
  ),
  '4-8': (
    'Joyful Fire',
    'Leo and Sagittarius are a fun-loving fire pair full of optimism and adventure. You both love laughter, travel, and big experiences, and your enthusiasm lifts each other up. Sagittarius\' honesty may occasionally bruise Leo\'s pride, but forgiveness comes quickly. This is a warm, generous, and exciting match that keeps the fun alive for years.'
  ),
  '4-9': (
    'Crown and Mountain',
    'Leo and Capricorn are both ambitious and dignified, but they express it differently. Leo seeks recognition and celebration, while Capricorn values quiet achievement. Together you can be a powerful team. Capricorn may need to show more warmth, and Leo may need to respect Capricorn\'s reserve. With mutual admiration, this pairing can reach impressive heights.'
  ),
  '4-10': (
    'Bright Opposites',
    'As opposite signs, Leo and Aquarius share a fascinating attraction. Leo brings warmth and personal passion, while Aquarius offers vision and independence. Leo may want more attention than Aquarius naturally gives, and Aquarius may need more space than Leo expects. When you learn from each other, this match balances heart and mind beautifully.'
  ),
  '4-11': (
    'Stage and Dream',
    'Leo and Pisces share creativity and romance. Leo loves to perform, and Pisces loves to dream, so artistic projects and romantic gestures flow easily. Leo protects sensitive Pisces, and Pisces adores Leo\'s warmth. Leo must be gentle with Pisces\' feelings, and Pisces should express needs clearly. With care, this pairing feels like a love story come true.'
  ),
  // Virgo
  '5-5': (
    'Perfect Order',
    'Two Virgos create a tidy, thoughtful, and supportive partnership. You understand each other\'s need for order and appreciate each other\'s hard work. Life together runs smoothly, with plenty of practical care. The challenge is criticism and worry, which can multiply when both of you are perfectionists. Practice gentleness and celebrate small joys, and this bond will flourish.'
  ),
  '5-6': (
    'Refined Taste',
    'Virgo and Libra share a love of beauty, refinement, and thoughtful conversation. Virgo brings practicality and care, while Libra offers charm and harmony. Virgo may find Libra indecisive, and Libra may feel Virgo is too critical. Yet both are polite and considerate. With patience, this pairing can create an elegant, well-balanced partnership.'
  ),
  '5-7': (
    'Quiet Depth',
    'Virgo and Scorpio make a thoughtful and loyal pair. Both are perceptive, private, and dedicated. Scorpio appreciates Virgo\'s reliability, and Virgo is intrigued by Scorpio\'s depth. Together you make an excellent team for solving problems and building trust. Avoid overanalyzing and holding grudges. This match grows deeper and stronger with time.'
  ),
  '5-8': (
    'Map and Compass',
    'Virgo loves details and planning, while Sagittarius prefers spontaneity and big ideas. This pairing can be challenging, but both are curious and love learning. Sagittarius can help Virgo relax and explore, and Virgo can help Sagittarius organize its adventures. Patience is key. With respect, you can enjoy a stimulating, growth-filled connection.'
  ),
  '5-9': (
    'Earthly Devotion',
    'Virgo and Capricorn are a natural earth match, practical, ambitious, and deeply reliable. You share a love of hard work, order, and long-term planning. Capricorn values Virgo\'s attention to detail, and Virgo admires Capricorn\'s determination. Remember to make room for fun and affection, so your partnership feels as joyful as it is productive.'
  ),
  '5-10': (
    'Smart Reformers',
    'Virgo and Aquarius both value intelligence and improving the world, but they approach life differently. Virgo focuses on practical details, while Aquarius dreams of big innovations. Virgo may find Aquarius unpredictable, and Aquarius may find Virgo rigid. Yet together you can make real progress. Respect for each other\'s methods makes this match work.'
  ),
  '5-11': (
    'Healing Hearts',
    'As opposite signs, Virgo and Pisces complement each other beautifully. Virgo brings structure and practicality, while Pisces offers imagination and compassion. Both are devoted helpers at heart. Virgo may need to soften criticism, and Pisces may need to ground its dreams. With kindness, this pairing becomes a deeply caring and healing connection.'
  ),
  // Libra
  '6-6': (
    'Mirror Romance',
    'Two Libras create a harmonious, romantic, and elegant partnership. You share a love of beauty, social life, and fairness, and you understand each other\'s need for balance. Decision-making can be slow, and both of you may avoid difficult topics. Practice honest communication, and this match becomes graceful, loving, and wonderfully balanced.'
  ),
  '6-7': (
    'Velvet and Steel',
    'Libra and Scorpio share a strong attraction, but your styles differ. Libra is social and light, while Scorpio is intense and private. Libra brings charm and balance, and Scorpio offers depth and passion. Jealousy and avoidance can create tension. When both are honest and committed, this pairing becomes a seductive and meaningful bond.'
  ),
  '6-8': (
    'Social Butterflies',
    'Libra and Sagittarius are a fun, sociable, and optimistic pair. You both love travel, culture, and good company. Sagittarius brings adventure and humor, while Libra adds charm and romance. Sagittarius\' bluntness may sometimes ruffle Libra, and Libra\'s indecision may frustrate Sagittarius. Overall, this pairing is light, joyful, and inspiring.'
  ),
  '6-9': (
    'Grace and Grit',
    'Libra and Capricorn are both cardinal signs with strong ambitions, but different priorities. Libra values harmony and relationships, while Capricorn focuses on goals and achievement. Together you can be an impressive team, blending charm with strategy. Capricorn may need to relax more, and Libra may need to be more decisive. Respect makes this pairing work.'
  ),
  '6-10': (
    'Ideal Minds',
    'Libra and Aquarius share a natural air harmony. You both love ideas, fairness, and social causes, and conversation flows effortlessly. Aquarius brings innovation, while Libra adds grace and diplomacy. Both value freedom and friendship within love. Emotional depth may need conscious effort, but this match is intellectually inspiring and genuinely friendly.'
  ),
  '6-11': (
    'Romantic Dream',
    'Libra and Pisces are both romantic and artistic, creating a gentle and loving pair. You enjoy music, art, and tender moments together. Libra brings balance and charm, while Pisces offers deep empathy and imagination. Both may avoid conflict, leaving issues unresolved. With honest communication, this pairing can feel like a beautiful dream come true.'
  ),
  // Scorpio
  '7-7': (
    'Deep Waters',
    'Two Scorpios create an intensely passionate and loyal connection. You understand each other\'s depth and need for trust like no one else can. The bond can be magnetic and transformative. Yet jealousy and power struggles can also be magnified. When both of you choose openness over secrecy, this pairing becomes one of the most powerful in the zodiac.'
  ),
  '7-8': (
    'Depth and Freedom',
    'Scorpio is intense and private, while Sagittarius is open and freedom-loving. This pairing can be challenging, as Scorpio seeks depth and Sagittarius seeks adventure. Yet there is real attraction: Scorpio is intrigued by Sagittarius\' honesty, and Sagittarius is fascinated by Scorpio\'s mystery. Trust and space are essential for this match to thrive.'
  ),
  '7-9': (
    'Power Couple',
    'Scorpio and Capricorn are a determined and loyal pair. Both are ambitious, strategic, and value commitment. Capricorn provides stability, and Scorpio adds emotional depth. Together you can achieve great things. Both may struggle to show vulnerability, so make space for tender moments. This is a strong, enduring, and quietly passionate bond.'
  ),
  '7-10': (
    'Fixed Rebels',
    'Scorpio and Aquarius are both fixed signs with strong wills and independent minds. Scorpio seeks emotional intensity, while Aquarius prefers intellectual connection. This can create friction, but also fascination. Both value loyalty and truth. When you respect each other\'s differences, this pairing becomes a surprising and transformative partnership.'
  ),
  '7-11': (
    'Mystic Bond',
    'Scorpio and Pisces share a deep, intuitive water connection. You understand each other\'s feelings without words, and both crave soulful intimacy. Scorpio protects Pisces, and Pisces softens Scorpio\'s intensity. This pairing feels almost spiritual. Be mindful of moodiness and over-dependence. Overall, this is a profoundly romantic and caring bond.'
  ),
  // Sagittarius
  '8-8': (
    'Endless Journey',
    'Two Sagittarians create a fun-loving, adventurous partnership full of travel, laughter, and big ideas. You understand each other\'s need for freedom and growth. The challenge is commitment and follow-through, as both may prefer exploring over settling down. When you share goals and adventures, this pairing becomes a joyful lifelong journey.'
  ),
  '8-9': (
    'Arrow and Summit',
    'Sagittarius is free-spirited and optimistic, while Capricorn is disciplined and practical. This pairing can be challenging, but both bring valuable lessons. Sagittarius teaches Capricorn to relax and enjoy life, and Capricorn helps Sagittarius build a solid foundation. Patience and humor make this match work and can turn it into a meaningful partnership.'
  ),
  '8-10': (
    'Future Seekers',
    'Sagittarius and Aquarius are a free-spirited, idealistic, and adventurous pair. You both value independence, honesty, and big ideas. Conversations about the future and the world flow easily. Neither of you is clingy, which makes this relationship relaxed and inspiring. Remember to share feelings as well as ideas, and this bond will thrive.'
  ),
  '8-11': (
    'Dreamers Abroad',
    'Sagittarius and Pisces are both ruled by Jupiter in traditional astrology, sharing a love of dreams, spirituality, and exploration. Sagittarius brings optimism and adventure, while Pisces offers empathy and imagination. Sagittarius\' bluntness may hurt Pisces, and Pisces\' sensitivity may puzzle Sagittarius. With kindness, this pairing can be magical.'
  ),
  // Capricorn
  '9-9': (
    'Slow Burn',
    'Two Capricorns create a stable, ambitious, and deeply committed partnership. You understand each other\'s drive and respect each other\'s goals. Life together is organized and secure. The challenge is remembering to have fun and express emotions. When you make time for affection and play, this pairing becomes a lasting and rewarding bond.'
  ),
  '9-10': (
    'Old and New',
    'Capricorn values tradition and structure, while Aquarius champions innovation and change. Both are ruled by Saturn in traditional astrology, giving you a shared sense of responsibility. Capricorn can help Aquarius make visions real, and Aquarius can help Capricorn think beyond convention. Respect and patience turn this match into a powerful partnership.'
  ),
  '9-11': (
    'Anchor and Sea',
    'Capricorn and Pisces complement each other beautifully. Capricorn offers stability and protection, while Pisces brings imagination and emotional depth. Capricorn helps Pisces ground its dreams, and Pisces helps Capricorn connect with feelings. Both are devoted partners at heart. With patience and understanding, this pairing becomes tender and lasting.'
  ),
  // Aquarius
  '10-10': (
    'Kindred Minds',
    'Two Aquarians create an unconventional, inspiring, and friendship-based partnership. You both value independence, ideas, and social causes, and you understand each other\'s need for freedom. Emotional expression may take extra effort. When you open your hearts as well as your minds, this pairing becomes a unique and deeply loyal bond.'
  ),
  '10-11': (
    'Visionary Hearts',
    'Aquarius and Pisces share idealism and compassion, but they express it differently. Aquarius thinks about humanity, while Pisces feels deeply for individuals. Aquarius may seem detached to Pisces, and Pisces may seem too emotional to Aquarius. Yet both are kind and imaginative. With understanding, this pairing can create something truly beautiful.'
  ),
  // Pisces
  '11-11': (
    'Twin Dreams',
    'Two Pisces create a tender, romantic, and imaginative partnership. You understand each other\'s emotions deeply and share a love of art, music, and dreams. The challenge is staying grounded, as both may drift into fantasy or avoid practical matters. With gentle structure and mutual support, this pairing becomes a beautiful, soulful bond.'
  ),
};

/// One paragraph for a pair of signs (order independent).
String pairText(int a, int b) => _pairs[_pairKey(a, b)]?.$2 ?? '';

/// Short title for a pair of signs (order independent).
String pairTitle(int a, int b) => _pairs[_pairKey(a, b)]?.$1 ?? '';
