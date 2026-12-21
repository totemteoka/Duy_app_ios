// Static numerology content (pure Dart).

class NumberMeaning {
  const NumberMeaning({
    required this.number,
    required this.title,
    required this.summary,
    required this.text,
    required this.strengths,
    required this.challenges,
  });

  final int number;
  final String title;
  final String summary;
  final String text;
  final List<String> strengths;
  final List<String> challenges;
}

/// Life path meanings for 1-9, 11, 22, 33.
const lifePathMeanings = <int, NumberMeaning>{
  1: NumberMeaning(
    number: 1,
    title: 'The Leader',
    summary: 'You are here to pioneer, stand on your own, and blaze new trails.',
    text:
        'Life Path 1 carries the energy of beginnings. You are independent, ambitious, and happiest when you are steering your own course. Original ideas come naturally, and you have the courage to act on them before others feel ready. People often look to you for direction, even when you did not ask to lead. Your journey is about building confidence without becoming stubborn, and learning that asking for help is a strength rather than a weakness. When you balance your drive with patience and empathy, you inspire others to find their own courage and become the trailblazer you were born to be.',
    strengths: ['Independence', 'Courage', 'Originality'],
    challenges: ['Impatience', 'Stubbornness', 'Difficulty delegating'],
  ),
  2: NumberMeaning(
    number: 2,
    title: 'The Peacemaker',
    summary: 'You are here to bring people together through sensitivity and cooperation.',
    text:
        'Life Path 2 is the number of partnership and harmony. You are intuitive, gentle, and remarkably good at sensing what others need. Friends trust you as a listener, and teams rely on you to smooth tensions and find common ground. Your quiet influence is often greater than you realize. The lesson of this path is learning to value your own needs as much as you value everyone else\'s. When you set healthy boundaries and trust your intuition, your diplomacy becomes a true gift, creating balance and kindness wherever you go.',
    strengths: ['Diplomacy', 'Intuition', 'Loyalty'],
    challenges: ['Over-sensitivity', 'Self-doubt', 'People-pleasing'],
  ),
  3: NumberMeaning(
    number: 3,
    title: 'The Communicator',
    summary: 'You are here to express yourself and spread joy through creativity.',
    text:
        'Life Path 3 sparkles with creativity, humor, and self-expression. You have a natural way with words, art, or performance, and your optimism can lift an entire room. Social and charming, you make friends easily and bring a playful spirit to everything you do. Your challenge is focus: with so many talents and ideas, it is easy to scatter your energy. You may also hide deeper feelings behind a cheerful face. When you commit to your creative gifts and allow yourself to be honest about your emotions, your voice can touch and inspire many people.',
    strengths: ['Creativity', 'Optimism', 'Charm'],
    challenges: ['Scattered energy', 'Avoiding hard feelings', 'Inconsistency'],
  ),
  4: NumberMeaning(
    number: 4,
    title: 'The Builder',
    summary: 'You are here to create lasting foundations through hard work and order.',
    text:
        'Life Path 4 is the number of stability, discipline, and dedication. You are practical, honest, and dependable, the kind of person others can count on when things get difficult. You enjoy turning ideas into solid results through careful planning and steady effort. Security matters to you, both for yourself and for the people you love. Your lesson is flexibility: life does not always follow the plan, and rigid thinking can hold you back. When you embrace change as part of the process, your patience and persistence allow you to build something truly enduring.',
    strengths: ['Reliability', 'Discipline', 'Practical skill'],
    challenges: ['Rigidity', 'Overworking', 'Resistance to change'],
  ),
  5: NumberMeaning(
    number: 5,
    title: 'The Adventurer',
    summary: 'You are here to experience freedom, change, and the variety of life.',
    text:
        'Life Path 5 thrives on freedom and discovery. You are curious, adaptable, and energized by travel, new people, and fresh experiences. Routine can feel like a cage, and you often learn best by diving straight into life. Your enthusiasm is magnetic, and you have a gift for helping others embrace change. The challenge on this path is finding balance between freedom and commitment, and avoiding restless overindulgence. When you channel your adventurous spirit into meaningful goals, you become a living example of how exciting and rewarding change can be.',
    strengths: ['Adaptability', 'Curiosity', 'Charisma'],
    challenges: ['Restlessness', 'Impulsiveness', 'Fear of commitment'],
  ),
  6: NumberMeaning(
    number: 6,
    title: 'The Nurturer',
    summary: 'You are here to care, protect, and create harmony for those you love.',
    text:
        'Life Path 6 is the number of love, responsibility, and service. You are warm, caring, and deeply devoted to family, friends, and community. People feel safe around you, and you naturally create beauty and comfort wherever you live. You have a strong sense of right and wrong and want to help everyone be their best. The lesson of this path is avoiding perfectionism and the urge to fix others. When you give care freely while also nurturing yourself, you become a source of healing and harmony for everyone around you.',
    strengths: ['Compassion', 'Responsibility', 'Generosity'],
    challenges: ['Perfectionism', 'Over-giving', 'Worrying about others'],
  ),
  7: NumberMeaning(
    number: 7,
    title: 'The Seeker',
    summary: 'You are here to search for truth, wisdom, and deeper understanding.',
    text:
        'Life Path 7 is the path of the thinker and the mystic. You are analytical, introspective, and drawn to the big questions of life. Surface answers rarely satisfy you; you prefer to research, reflect, and discover the truth for yourself. Solitude recharges you, and your inner world is rich and fascinating. Your challenge is trusting others and opening your heart, since you can feel misunderstood or isolated. When you balance your search for knowledge with faith and connection, your insight becomes a guiding light for others.',
    strengths: ['Wisdom', 'Analytical mind', 'Intuition'],
    challenges: ['Isolation', 'Skepticism', 'Overthinking'],
  ),
  8: NumberMeaning(
    number: 8,
    title: 'The Powerhouse',
    summary: 'You are here to master ambition, achievement, and personal power.',
    text:
        'Life Path 8 carries the energy of ambition, authority, and accomplishment. You are goal-oriented, confident, and capable of handling big responsibilities. Many people with this number have a talent for organization and leadership, and they enjoy seeing their efforts turn into tangible success. Your lesson is balance: true power comes from using your strength wisely and generously. When you pair ambition with integrity and remember to enjoy the people around you, your achievements become meaningful as well as impressive.',
    strengths: ['Ambition', 'Leadership', 'Resilience'],
    challenges: ['Workaholism', 'Control issues', 'Materialism'],
  ),
  9: NumberMeaning(
    number: 9,
    title: 'The Humanitarian',
    summary: 'You are here to serve, give generously, and make the world kinder.',
    text:
        'Life Path 9 is the number of compassion and completion. You are idealistic, generous, and deeply moved by the needs of others. Many people with this path feel called to make a difference, whether through art, teaching, healing, or service. You see the bigger picture and accept people from all walks of life. Your lesson is letting go: of old hurts, of the past, and of the need to save everyone. When you release what no longer serves you, your wisdom and kindness can touch countless lives.',
    strengths: ['Compassion', 'Idealism', 'Wisdom'],
    challenges: ['Martyrdom', 'Difficulty letting go', 'Emotional distance'],
  ),
  11: NumberMeaning(
    number: 11,
    title: 'The Intuitive',
    summary: 'A master number of inspiration, insight, and spiritual awareness.',
    text:
        'Life Path 11 is a master number that carries heightened intuition and inspiration. You are sensitive, visionary, and often sense things before they happen. Many 11s feel a calling to uplift others through creativity, teaching, or healing. Your energy is powerful but can also feel overwhelming, leading to nervous tension or self-doubt. The lesson of this path is trusting your inner voice and grounding your ideas in practical action. When you embrace your sensitivity as a gift, you become a beacon of inspiration and hope for many people.',
    strengths: ['Intuition', 'Inspiration', 'Idealism'],
    challenges: ['Nervous energy', 'Self-doubt', 'Over-sensitivity'],
  ),
  22: NumberMeaning(
    number: 22,
    title: 'The Master Builder',
    summary: 'A master number of vision made real on a grand scale.',
    text:
        'Life Path 22 is the master builder, combining the vision of 11 with the practicality of 4. You have the rare ability to turn big dreams into concrete reality. Many 22s feel driven to create something that benefits many people, such as a business, an institution, or a lasting body of work. With this potential comes pressure, and you may feel weighed down by high expectations. Your lesson is patience and self-trust. When you build step by step, your achievements can leave a lasting legacy.',
    strengths: ['Vision', 'Practical genius', 'Leadership'],
    challenges: ['Pressure to succeed', 'Perfectionism', 'Overwhelm'],
  ),
  33: NumberMeaning(
    number: 33,
    title: 'The Master Teacher',
    summary: 'A master number of compassion, healing, and selfless guidance.',
    text:
        'Life Path 33 is the master teacher, a rare and powerful number of unconditional love and service. You are deeply compassionate, nurturing, and devoted to helping others grow. Many 33s become mentors, healers, or caregivers who lead by example. Your sensitivity allows you to understand the struggles of others with remarkable depth. The lesson of this path is caring for yourself while caring for the world, and avoiding the burden of trying to fix everything. When balanced, your love becomes a true source of healing.',
    strengths: ['Compassion', 'Healing presence', 'Wisdom'],
    challenges: ['Self-sacrifice', 'Taking on too much', 'Idealistic expectations'],
  ),
};

/// Personal day meanings 1-9.
const personalDayMeanings = <int, String>{
  1: 'A day of fresh starts. Energy favors new beginnings, bold decisions, and taking the lead. Start that project you have been putting off, speak up for your ideas, and trust your instincts. Independence brings rewards today, so do not wait for permission to move forward.',
  2: 'A day for patience and partnership. Cooperation works better than force, so listen closely, collaborate, and look for gentle compromises. Small gestures of kindness carry extra weight. Pay attention to your intuition and to the feelings of those around you; harmony is your strength today.',
  3: 'A day to express yourself. Creativity, conversation, and joy are highlighted, so share your ideas, reach out to friends, and let your playful side shine. Social plans and artistic projects are favored. Keep your focus loose but intentional, and let a little fun lead the way.',
  4: 'A day for steady work. Organize, plan, and tackle the practical tasks on your list. Progress may feel slow, but the foundations you lay today will last. Stay disciplined, keep your promises, and take satisfaction in a job done carefully and well.',
  5: 'A day of change and movement. Expect surprises, new information, or a sudden opportunity. Stay flexible and curious, and say yes to something different. Travel, learning, and spontaneous plans are favored. Just avoid impulsive decisions you might regret later.',
  6: 'A day for love and responsibility. Focus on home, family, and the people who need you. Acts of care, beauty, and service bring deep satisfaction. It is a good time to resolve a misunderstanding or make your space more comfortable. Remember to care for yourself too.',
  7: 'A day for reflection. Slow down, spend time alone, and turn your attention inward. Study, research, meditation, and quiet walks are favored over busy social plans. Trust your inner voice; answers you have been seeking may arrive through intuition rather than effort.',
  8: 'A day of power and achievement. Focus on goals, finances, and career moves. Your confidence and authority are strong, so negotiate, make decisions, and take charge of important matters. Use your influence wisely and generously, and the results can be impressive.',
  9: 'A day of completion and release. Tie up loose ends, let go of what no longer serves you, and make space for something new. Generosity and compassion are highlighted, so help someone in need. Endings today clear the path for fresh beginnings tomorrow.',
};

int _digitSum(int n) {
  var x = n.abs();
  var s = 0;
  while (x > 0) {
    s += x % 10;
    x ~/= 10;
  }
  return s;
}

/// Reduce digits of n to a single digit (keep 11, 22, 33 when keepMaster).
int reduceNumber(int n, {bool keepMaster = true}) {
  var x = n.abs();
  while (x > 9) {
    if (keepMaster && (x == 11 || x == 22 || x == 33)) return x;
    x = _digitSum(x);
  }
  return x;
}

/// Life path from birth date: reduce month, day, year separately, then sum
/// and reduce (master numbers kept).
int lifePathNumber(DateTime birth) {
  final m = reduceNumber(birth.month);
  final d = reduceNumber(birth.day);
  final y = reduceNumber(birth.year);
  return reduceNumber(m + d + y);
}

/// Personal day number 1-9 (no master numbers).
int personalDayNumber(DateTime birth, DateTime date) {
  final total = birth.month +
      birth.day +
      _digitSum(date.year) +
      date.month +
      date.day;
  final r = reduceNumber(total, keepMaster: false);
  return r == 0 ? 9 : r;
}
