import 'profile.dart';

enum Slot { breakfast('Breakfast'), lunch('Lunch'), dinner('Dinner'), snack('Snack'); const Slot(this.label); final String label; }

/// Món gợi ý. Calo và đạm là ước lượng cho một phần thường.
class Meal {
  const Meal(this.name, this.slot, this.kcal, this.protein, this.items, this.how, {this.veg = false, this.goals = Goal.values});
  final String name, how;
  final Slot slot;
  final int kcal, protein;
  final List<String> items;
  final bool veg;
  final List<Goal> goals;
}

const _light = [Goal.lose, Goal.keep], _big = [Goal.keep, Goal.build];

const meals = [
  Meal('Greek yogurt, oats and berries', Slot.breakfast, 340, 24, ['Greek yogurt', 'Rolled oats', 'Berries', 'Walnuts'], 'Layer in a bowl. Leave overnight for a softer texture.', veg: true),
  Meal('Two eggs, wholegrain toast, tomato', Slot.breakfast, 360, 20, ['Eggs', 'Wholegrain bread', 'Tomatoes', 'Olive oil'], 'Cook the eggs any way you like in a teaspoon of oil.', veg: true),
  Meal('Chicken pho, extra herbs', Slot.breakfast, 430, 28, ['Chicken breast', 'Rice noodles', 'Bean sprouts', 'Fresh herbs', 'Clear broth'], 'Ask for more herbs and sprouts, and leave some broth to cut the salt.'),
  Meal('Banana peanut oatmeal', Slot.breakfast, 480, 18, ['Rolled oats', 'Milk or soy milk', 'Bananas', 'Peanut butter'], 'Simmer oats in milk for 5 minutes, stir in the rest.', veg: true, goals: _big),
  Meal('Tofu scramble with spinach', Slot.breakfast, 310, 22, ['Firm tofu', 'Spinach', 'Turmeric', 'Wholegrain bread'], 'Crumble tofu into a hot pan, add spinach at the end.', veg: true, goals: _light),
  Meal('Egg banh mi, more vegetables', Slot.breakfast, 420, 18, ['Small baguette', 'Eggs', 'Cucumber', 'Pickled carrot', 'Fresh herbs'], 'Skip the mayo, double the cucumber and herbs.', veg: true),
  Meal('Apple cinnamon overnight oats', Slot.breakfast, 360, 16, ['Rolled oats', 'Milk or soy milk', 'Apples', 'Greek yogurt'], 'Stir before bed, eat in the morning.', veg: true),
  Meal('Veggie omelette with mushrooms', Slot.breakfast, 320, 22, ['Eggs', 'Mushrooms', 'Spinach', 'Olive oil'], 'Cook the vegetables first, then pour in the eggs.', veg: true, goals: _light),
  Meal('Congee with shredded chicken', Slot.breakfast, 380, 26, ['Rice', 'Chicken breast', 'Ginger', 'Spring onions'], 'Simmer a small cup of rice in lots of water. Freezes in portions.'),
  Meal('Smoked salmon on rye', Slot.breakfast, 350, 24, ['Smoked salmon', 'Rye bread', 'Cottage cheese', 'Cucumber'], 'Two slices, plenty of pepper and lemon.'),
  Meal('Peanut soy smoothie bowl', Slot.breakfast, 490, 24, ['Milk or soy milk', 'Bananas', 'Peanut butter', 'Rolled oats', 'Berries'], 'Blend thick and eat with a spoon, so it fills you.', veg: true, goals: _big),
  Meal('Sticky rice with mung beans, small bowl', Slot.breakfast, 430, 14, ['Sticky rice', 'Mung beans', 'Sesame seeds'], 'A small bowl is plenty. Add a boiled egg for protein.', veg: true),

  Meal('Grilled fish, brown rice, greens', Slot.lunch, 480, 36, ['White fish', 'Brown rice', 'Leafy greens', 'Lemon'], 'Grill 4 minutes a side. Steam the greens for 2.'),
  Meal('Chicken rice bowl', Slot.lunch, 560, 40, ['Chicken breast', 'Rice', 'Cucumber', 'Carrots', 'Soy sauce'], 'Cook extra tonight and lunch is ready tomorrow.'),
  Meal('Lentil and vegetable soup', Slot.lunch, 390, 22, ['Red lentils', 'Carrots', 'Onions', 'Canned tomatoes', 'Wholegrain bread'], 'Simmer everything for 20 minutes. Freezes well.', veg: true, goals: _light),
  Meal('Tuna and white bean salad', Slot.lunch, 420, 34, ['Canned tuna', 'White beans', 'Red onion', 'Leafy greens', 'Olive oil'], 'No cooking. Mix, squeeze lemon on top.', goals: _light),
  Meal('Beef and broccoli with rice', Slot.lunch, 620, 42, ['Lean beef', 'Broccoli', 'Rice', 'Garlic', 'Soy sauce'], 'Hot pan, two minutes for beef, three for broccoli.', goals: _big),
  Meal('Chickpea wrap', Slot.lunch, 460, 18, ['Chickpeas', 'Wholegrain wraps', 'Greek yogurt', 'Cucumber', 'Leafy greens'], 'Mash chickpeas with yogurt, lemon and pepper.', veg: true),
  Meal('Tofu noodle bowl', Slot.lunch, 520, 26, ['Firm tofu', 'Rice noodles', 'Carrots', 'Fresh herbs', 'Peanuts'], 'Pan-fry tofu until golden, toss with lime and herbs.', veg: true),
  Meal('Fresh spring rolls with prawns', Slot.lunch, 380, 26, ['Rice paper', 'Prawns', 'Rice noodles', 'Lettuce', 'Fresh herbs'], 'Roll at the table. Go easy on the dipping sauce.', goals: _light),
  Meal('Turkey and hummus wrap', Slot.lunch, 470, 32, ['Turkey breast', 'Wholegrain wraps', 'Hummus', 'Bell peppers', 'Leafy greens'], 'Roll tight, cut in half, take it to work.'),
  Meal('Quinoa and black bean bowl', Slot.lunch, 500, 20, ['Quinoa', 'Black beans', 'Corn', 'Avocado', 'Tomatoes'], 'Lime, coriander and a pinch of cumin.', veg: true),
  Meal('Bun thit nuong, more greens', Slot.lunch, 540, 30, ['Lean pork', 'Rice noodles', 'Lettuce', 'Pickled carrot', 'Fresh herbs'], 'Half the noodles, double the lettuce and herbs.'),
  Meal('Baked sweet potato with tuna', Slot.lunch, 450, 32, ['Sweet potatoes', 'Canned tuna', 'Greek yogurt', 'Corn'], 'Eight minutes in the microwave for the potato.', goals: _light),
  Meal('Egg fried rice with peas', Slot.lunch, 590, 24, ['Rice', 'Eggs', 'Peas', 'Carrots', 'Spring onions'], 'Use cold rice from yesterday and one spoon of oil.', veg: true, goals: _big),
  Meal('Minestrone with beans', Slot.lunch, 400, 18, ['White beans', 'Carrots', 'Canned tomatoes', 'Wholegrain pasta', 'Onions'], 'A big pot is lunch for three days.', veg: true),

  Meal('Salmon, potatoes, green beans', Slot.dinner, 560, 38, ['Salmon', 'Potatoes', 'Green beans', 'Lemon'], 'One tray, 200°C, 20 minutes.'),
  Meal('Sour fish soup with rice', Slot.dinner, 460, 34, ['White fish', 'Tomatoes', 'Pineapple', 'Fresh herbs', 'Rice'], 'A canh chua style soup: light, warm and full of vegetables.'),
  Meal('Chicken stir-fry, many colours', Slot.dinner, 450, 38, ['Chicken breast', 'Bell peppers', 'Broccoli', 'Garlic', 'Rice'], 'Two fists of vegetables for one palm of chicken.', goals: _light),
  Meal('Bean chili', Slot.dinner, 480, 26, ['Kidney beans', 'Canned tomatoes', 'Bell peppers', 'Onions', 'Rice'], 'Better the next day. Make a big pot.', veg: true),
  Meal('Tofu and tomato, steamed greens', Slot.dinner, 420, 24, ['Firm tofu', 'Tomatoes', 'Leafy greens', 'Garlic', 'Rice'], 'Simmer tofu in fresh tomato sauce for 10 minutes.', veg: true),
  Meal('Lean pork, egg and rice', Slot.dinner, 640, 44, ['Lean pork', 'Eggs', 'Rice', 'Leafy greens'], 'Use loin instead of belly and keep the sauce light.', goals: _big),
  Meal('Wholegrain pasta with lentils', Slot.dinner, 610, 30, ['Wholegrain pasta', 'Red lentils', 'Canned tomatoes', 'Garlic', 'Parmesan'], 'Lentils melt into the sauce and bring the protein.', veg: true, goals: _big),
  Meal('Prawn and vegetable curry', Slot.dinner, 520, 32, ['Prawns', 'Light coconut milk', 'Bell peppers', 'Green beans', 'Rice'], 'Curry paste, ten minutes, done.'),
  Meal('Steamed fish with ginger', Slot.dinner, 430, 38, ['White fish', 'Ginger', 'Spring onions', 'Leafy greens', 'Rice'], 'Steam 8 to 10 minutes, a little soy sauce on top.', goals: _light),
  Meal('Chicken and vegetable tray bake', Slot.dinner, 540, 42, ['Chicken thighs', 'Carrots', 'Red onion', 'Potatoes', 'Olive oil'], 'Everything on one tray, 200°C, 35 minutes. Check that the chicken is cooked through.'),
  Meal('Paneer and spinach', Slot.dinner, 560, 28, ['Paneer', 'Spinach', 'Onions', 'Canned tomatoes', 'Rice'], 'Brown the paneer first, add spinach at the end.', veg: true, goals: _big),
  Meal('Turkey meatballs with courgette', Slot.dinner, 470, 38, ['Turkey mince', 'Courgettes', 'Canned tomatoes', 'Garlic', 'Wholegrain pasta'], 'Half pasta, half courgette ribbons.'),
  Meal('Tempeh stir-fry', Slot.dinner, 500, 28, ['Tempeh', 'Broccoli', 'Carrots', 'Soy sauce', 'Rice'], 'Fry the tempeh until crisp, then add the vegetables.', veg: true),
  Meal('Vegetable omelette and salad', Slot.dinner, 390, 24, ['Eggs', 'Bell peppers', 'Tomatoes', 'Leafy greens', 'Wholegrain bread'], 'Dinner in ten minutes when the day was long.', veg: true, goals: _light),

  Meal('Apple and a handful of nuts', Slot.snack, 200, 5, ['Apples', 'Walnuts'], 'A thumb-sized pile of nuts is enough.', veg: true),
  Meal('Boiled egg and carrot sticks', Slot.snack, 120, 7, ['Eggs', 'Carrots'], 'Boil six at once for the week.', veg: true, goals: _light),
  Meal('Edamame', Slot.snack, 170, 15, ['Edamame'], 'Three minutes in boiling water, pinch of salt.', veg: true),
  Meal('Cottage cheese and pineapple', Slot.snack, 210, 22, ['Cottage cheese', 'Pineapple'], 'Good after training.', veg: true),
  Meal('Peanut butter banana toast', Slot.snack, 310, 10, ['Wholegrain bread', 'Peanut butter', 'Bananas'], 'One hour before a hard session.', veg: true, goals: _big),
  Meal('Orange and pumpkin seeds', Slot.snack, 180, 7, ['Oranges', 'Pumpkin seeds'], 'Easy to keep in a bag.', veg: true),
  Meal('Hummus with cucumber', Slot.snack, 160, 6, ['Hummus', 'Cucumber'], 'Two spoons of hummus, as much cucumber as you like.', veg: true, goals: _light),
  Meal('Warm soy milk and a banana', Slot.snack, 230, 10, ['Milk or soy milk', 'Bananas'], 'Unsweetened soy milk, gently heated.', veg: true),
  Meal('Yogurt with honey and walnuts', Slot.snack, 270, 16, ['Greek yogurt', 'Honey', 'Walnuts'], 'One teaspoon of honey is enough.', veg: true, goals: _big),
  Meal('Corn on the cob', Slot.snack, 130, 5, ['Corn'], 'Steamed or grilled, no butter needed.', veg: true),

  Meal('Wholegrain pancakes with cottage cheese', Slot.breakfast, 410, 24, ['Wholemeal flour', 'Eggs', 'Cottage cheese', 'Berries'], 'Mix flour, egg and cheese. Cook small ones in a dry pan.', veg: true),
  Meal('Bean and egg breakfast wrap', Slot.breakfast, 430, 22, ['Wholegrain wraps', 'Eggs', 'Black beans', 'Tomatoes'], 'Scramble the eggs, warm the beans, roll it up.', veg: true),
  Meal('Miso soup, rice and egg', Slot.breakfast, 350, 18, ['Miso paste', 'Silken tofu', 'Rice', 'Eggs', 'Spring onions'], 'Stir the miso in at the end. Do not boil it.', veg: true),
  Meal('Chia pudding with mango', Slot.breakfast, 330, 14, ['Chia seeds', 'Milk or soy milk', 'Mango', 'Greek yogurt'], 'Stir twice in the first ten minutes, then leave it overnight.', veg: true, goals: _light),
  Meal('Sardines on toast with salad', Slot.lunch, 420, 28, ['Canned sardines', 'Wholegrain bread', 'Lemon', 'Mixed salad'], 'Mash the sardines with lemon and pepper. Eat the soft bones for calcium.'),
  Meal('Falafel bowl', Slot.lunch, 520, 20, ['Falafel', 'Bulgur', 'Cucumber', 'Tomatoes', 'Greek yogurt'], 'Bake the falafel instead of frying it.', veg: true),
  Meal('Chicken Caesar, lighter', Slot.lunch, 430, 36, ['Chicken breast', 'Romaine lettuce', 'Greek yogurt', 'Parmesan', 'Wholegrain bread'], 'Yogurt, lemon and garlic make the dressing.', goals: _light),
  Meal('Dal with brown rice', Slot.lunch, 480, 21, ['Red lentils', 'Brown rice', 'Spinach', 'Turmeric', 'Onions'], 'Cook a big pot. It tastes better the next day.', veg: true),
  Meal('Bibimbap', Slot.lunch, 560, 26, ['Rice', 'Lean beef', 'Eggs', 'Carrots', 'Spinach', 'Bean sprouts'], 'Use any vegetables you have. Go easy on the chili paste.', goals: _big),
  Meal('Shakshuka with wholegrain bread', Slot.dinner, 440, 22, ['Eggs', 'Canned tomatoes', 'Peppers', 'Onions', 'Wholegrain bread'], 'Simmer the sauce, make four hollows, crack in the eggs.', veg: true),
  Meal('Mackerel, beetroot and potatoes', Slot.dinner, 560, 32, ['Mackerel', 'Beetroot', 'Potatoes', 'Plain yogurt'], 'Grill the fish skin side up for eight minutes.', goals: _big),
  Meal('Chicken fajitas', Slot.dinner, 540, 36, ['Chicken breast', 'Peppers', 'Onions', 'Wholegrain wraps', 'Avocado'], 'High heat, short time. Everyone builds their own.'),
  Meal('Mushroom and barley stew', Slot.dinner, 430, 16, ['Pearl barley', 'Mushrooms', 'Carrots', 'White beans'], 'Forty quiet minutes on low heat. Freezes well.', veg: true),
  Meal('Stuffed peppers', Slot.dinner, 460, 24, ['Peppers', 'Lean minced beef', 'Brown rice', 'Canned tomatoes'], 'Fill, cover and bake for 35 minutes.'),
  Meal('Rice paper rolls with tofu', Slot.dinner, 390, 20, ['Rice paper', 'Firm tofu', 'Fresh herbs', 'Carrots', 'Lettuce'], 'Dip each sheet for a few seconds only.', veg: true, goals: _light),
  Meal('Roasted chickpeas', Slot.snack, 180, 9, ['Canned chickpeas', 'Olive oil', 'Paprika'], 'Dry them well, then bake until they rattle.', veg: true),
  Meal('Pear and a slice of cheese', Slot.snack, 190, 7, ['Pears', 'Cheese'], 'Sweet and salty, ready in a minute.', veg: true),
  Meal('Tuna on rice crackers', Slot.snack, 160, 16, ['Canned tuna', 'Rice crackers', 'Lemon'], 'Mix the tuna with lemon and pepper.'),
];

/// Thực đơn một ngày. Cùng ngày thì luôn ra cùng món, đổi [shuffle] thì ra món khác.
List<Meal> menuFor(DateTime day, Goal goal, bool veg, {int shuffle = 0}) {
  final n = DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/ 86400000;
  return [
    for (final s in Slot.values)
      if ([for (final m in meals) if (m.slot == s && m.goals.contains(goal) && (!veg || m.veg)) m] case final List<Meal> l when l.isNotEmpty)
        l[(n + shuffle * (s.index + 1) + s.index * 2) % l.length],
  ];
}

const swaps = [
  ('Sweet milk tea', 'Unsweetened tea with a splash of milk', 'Saves about 10 teaspoons of sugar'),
  ('White rice, two bowls', 'One bowl and an extra fist of vegetables', 'Same full plate, slower energy'),
  ('Instant noodles', 'Same noodles, half the packet, plus egg and greens', 'Half the salt, more protein'),
  ('Fruit juice', 'The whole fruit', 'Keeps the fibre'),
  ('Crisps at the desk', 'Roasted chickpeas or nuts', 'Crunch with protein'),
  ('Creamy coffee with syrup', 'Coffee with milk, no syrup', 'Less sugar before 9 am'),
  ('Ice cream every night', 'Frozen banana blended with yogurt', 'Same spoon, more protein'),
  ('Sausage or processed meat', 'Chicken, fish, egg or tofu', 'Less salt and saturated fat'),
  ('Sweet breakfast cereal', 'Oats with fruit', 'Keeps you full until lunch'),
  ('Extra fish or soy sauce', 'Lime, chili, garlic and herbs', 'Big taste, less salt'),
  ('Second beer', 'Sparkling water with lime', 'Better sleep tonight'),
  ('Fried chicken', 'Oven-baked chicken, skin off', 'Around half the fat'),
];
