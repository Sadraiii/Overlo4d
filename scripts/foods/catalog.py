#!/usr/bin/env python3
"""Writes the built-in food list from USDA FoodData Central, SR Legacy (public domain).

Usage: python3 -I scripts/foods/catalog.py <folder with food.csv and food_nutrient.csv>
Data: https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_sr_legacy_food_csv_2018-04.zip

A food is (id, name shown in the app, exact USDA description, serving). The serving is
(grams, label) or None. Ids are saved in the food log, so never change one.
The few foods USDA doesn't list carry their own per-100 g values instead of a description.
"""
import csv
import pathlib
import sys

OUTPUT = pathlib.Path(__file__).parents[2] / "Packages/Overlo4dCore/Sources/Overlo4dCore/CommonFoodsData.swift"

# USDA nutrient ids, in the order of the Swift arguments. Sodium is listed in mg.
NUTRIENTS = {"kcal": "1008", "c": "1005", "p": "1003", "f": "1004", "fiber": "1079", "sugar": "2000", "sat": "1258", "sodium": "1093"}
REQUIRED = ("kcal", "c", "p", "f")

FISH = "Fish, "
NUTS = "Nuts, "
BOILED = "mature seeds, cooked, boiled, without salt"
DRAINED = "cooked, boiled, drained, without salt"

SECTIONS = [
    ("Meat and poultry", [
        ("chicken-breast", "Chicken breast, cooked", "Chicken, broilers or fryers, breast, meat only, cooked, roasted", (150, "1 breast")),
        ("chicken-thigh", "Chicken thigh, cooked", "Chicken, broilers or fryers, thigh, meat only, cooked, roasted", (100, "1 thigh")),
        ("chicken-drumstick", "Chicken drumstick with skin, cooked", "Chicken, broilers or fryers, drumstick, meat and skin, cooked, roasted", None),
        ("chicken-wing", "Chicken wing with skin, cooked", "Chicken, broilers or fryers, wing, meat and skin, cooked, roasted", None),
        ("chicken-mince", "Chicken mince, cooked", "Chicken, ground, crumbles, cooked, pan-browned", None),
        ("turkey", "Turkey breast, cooked", "Turkey, whole, breast, meat only, cooked, roasted", None),
        ("turkey-mince", "Turkey mince, cooked", "Turkey, Ground, cooked", None),
        ("duck", "Duck, meat and skin, roasted", "Duck, domesticated, meat and skin, cooked, roasted", None),
        ("beef-mince-5", "Beef mince 5% fat, cooked", "Beef, ground, 95% lean meat / 5% fat, patty, cooked, broiled", None),
        ("beef-mince", "Beef mince 10% fat, cooked", "Beef, ground, 90% lean meat / 10% fat, patty, cooked, broiled", None),
        ("beef-mince-15", "Beef mince 15% fat, cooked", "Beef, ground, 85% lean meat / 15% fat, patty, cooked, broiled", None),
        ("beef-mince-20", "Beef mince 20% fat, cooked", "Beef, ground, 80% lean meat / 20% fat, patty, cooked, broiled", None),
        ("steak", "Beef steak, grilled", 'Beef, top sirloin, steak, separable lean only, trimmed to 1/8" fat, choice, cooked, broiled', (200, "1 steak")),
        ("beef-tenderloin", "Beef tenderloin steak, grilled", 'Beef, tenderloin, steak, separable lean only, trimmed to 1/8" fat, choice, cooked, broiled', (170, "1 steak")),
        ("pork-tenderloin", "Pork tenderloin, roasted", "Pork, fresh, loin, tenderloin, separable lean only, cooked, roasted", None),
        ("pork-loin", "Pork loin, roasted", "Pork, fresh, loin, whole, separable lean and fat, cooked, roasted", None),
        ("pork-sausage", "Pork sausage, fried", "Pork sausage, link/patty, cooked, pan-fried", (27, "1 patty")),
        ("bacon", "Bacon, fried", "Pork, cured, bacon, pre-sliced, cooked, pan-fried", None),
        ("ham", "Ham, sliced", "Ham, sliced, regular (approximately 11% fat)", None),
        ("salami", "Salami, pork", "Salami, dry or hard, pork", None),
        ("frankfurter", "Frankfurter, beef", "Frankfurter, beef, heated", (48, "1 frankfurter")),
        ("lamb-loin", "Lamb loin, grilled", 'Lamb, loin, separable lean only, trimmed to 1/4" fat, choice, cooked, broiled', None),
        ("chicken-liver", "Chicken liver, cooked", "Chicken, liver, all classes, cooked, simmered", None),
        ("beef-liver", "Beef liver, cooked", "Beef, variety meats and by-products, liver, cooked, braised", None),
    ]),
    ("Fish and seafood", [
        ("salmon", "Salmon, cooked", FISH + "salmon, Atlantic, farmed, cooked, dry heat", (125, "1 fillet")),
        ("salmon-wild", "Salmon, wild, cooked", FISH + "salmon, Atlantic, wild, cooked, dry heat", (125, "1 fillet")),
        ("salmon-smoked", "Smoked salmon", FISH + "salmon, chinook, smoked, (lox), regular", None),
        ("cod", "Cod, cooked", FISH + "cod, Atlantic, cooked, dry heat", (125, "1 fillet")),
        ("haddock", "Haddock, cooked", FISH + "haddock, cooked, dry heat", (150, "1 fillet")),
        ("pollock", "Pollock, cooked", FISH + "pollock, Atlantic, cooked, dry heat", None),
        ("tilapia", "Tilapia, cooked", FISH + "tilapia, cooked, dry heat", (87, "1 fillet")),
        ("trout", "Trout, cooked", FISH + "trout, rainbow, farmed, cooked, dry heat", (71, "1 fillet")),
        ("mackerel", "Mackerel, cooked", FISH + "mackerel, Atlantic, cooked, dry heat", (88, "1 fillet")),
        ("herring", "Herring, cooked", FISH + "herring, Atlantic, cooked, dry heat", None),
        ("herring-pickled", "Herring, pickled", FISH + "herring, Atlantic, pickled", None),
        ("tuna-steak", "Tuna steak, cooked", FISH + "tuna, yellowfin, fresh, cooked, dry heat", None),
        ("tuna-can", "Tuna in water, drained", FISH + "tuna, light, canned in water, drained solids (Includes foods for USDA's Food Distribution Program)", (112, "1 can")),
        ("tuna-oil", "Tuna in oil, drained", FISH + "tuna, light, canned in oil, drained solids", (112, "1 can")),
        ("sardines", "Sardines in oil, drained", FISH + "sardine, Atlantic, canned in oil, drained solids with bone", None),
        ("anchovies", "Anchovies in oil", FISH + "anchovy, european, canned in oil, drained solids", None),
        ("fish-fingers", "Fish fingers", FISH + "fish sticks, frozen, prepared", (57, "2 fingers")),
        ("shrimp", "Shrimp, cooked", "Crustaceans, shrimp, cooked", None),
        ("crab", "Crab, cooked", "Crustaceans, crab, blue, cooked, moist heat", None),
        ("lobster", "Lobster, cooked", "Crustaceans, lobster, northern, cooked, moist heat", None),
        ("mussels", "Mussels, cooked", "Mollusks, mussel, blue, cooked, moist heat", None),
        ("squid", "Squid, fried", "Mollusks, squid, mixed species, cooked, fried", None),
    ]),
    ("Eggs and dairy", [
        ("egg", "Egg", "Egg, whole, raw, fresh", (50, "1 large egg")),
        ("egg-white", "Egg white", "Egg, white, raw, fresh", (33, "1 egg white")),
        ("egg-yolk", "Egg yolk", "Egg, yolk, raw, fresh", (17, "1 yolk")),
        ("egg-boiled", "Egg, hard-boiled", "Egg, whole, cooked, hard-boiled", (50, "1 large egg")),
        ("egg-fried", "Egg, fried", "Egg, whole, cooked, fried", (46, "1 large egg")),
        ("egg-scrambled", "Egg, scrambled", "Egg, whole, cooked, scrambled", (61, "1 large egg")),
        ("milk-whole", "Milk, whole", "Milk, whole, 3.25% milkfat, with added vitamin D", (250, "1 glass")),
        ("milk-semi", "Milk, semi-skimmed", "Milk, reduced fat, fluid, 2% milkfat, with added vitamin A and vitamin D", (250, "1 glass")),
        ("milk-skim", "Milk, skimmed", "Milk, nonfat, fluid, with added vitamin A and vitamin D (fat free or skim)", (250, "1 glass")),
        ("chocolate-milk", "Chocolate milk", "Milk, chocolate, fluid, commercial, reduced fat, with added vitamin A and vitamin D", (250, "1 glass")),
        ("buttermilk", "Buttermilk", "Milk, buttermilk, fluid, cultured, lowfat", (250, "1 glass")),
        ("greek-yogurt", "Greek yogurt, fat free", "Yogurt, Greek, plain, nonfat (Includes foods for USDA's Food Distribution Program)", (170, "1 pot")),
        ("greek-yogurt-whole", "Greek yogurt, full fat", "Yogurt, Greek, plain, whole milk", (170, "1 pot")),
        ("yogurt", "Yogurt, plain whole milk", "Yogurt, plain, whole milk", (170, "1 pot")),
        ("yogurt-fruit", "Yogurt, fruit, low fat", "Yogurt, fruit, low fat, 10 grams protein per 8 ounce", (170, "1 pot")),
        ("skyr", "Skyr, plain", {"kcal": 63, "c": 4, "p": 11, "f": 0.2, "sugar": 4}, (150, "1 pot")),
        ("cottage", "Cottage cheese", "Cheese, cottage, creamed, large or small curd", None),
        ("cottage-low", "Cottage cheese, low fat", "Cheese, cottage, lowfat, 2% milkfat", None),
        ("cream-cheese", "Cream cheese", "Cheese, cream", (15, "1 tbsp")),
        ("cheddar", "Cheddar cheese", "Cheese, cheddar, sharp, sliced", (30, "1 slice")),
        ("mozzarella", "Mozzarella", "Cheese, mozzarella, whole milk", (125, "1 ball")),
        ("gouda", "Gouda", "Cheese, gouda", (30, "1 slice")),
        ("edam", "Edam", "Cheese, edam", (30, "1 slice")),
        ("swiss", "Swiss cheese", "Cheese, swiss", (28, "1 slice")),
        ("parmesan", "Parmesan", "Cheese, parmesan, hard", (10, "1 tbsp grated")),
        ("feta", "Feta", "Cheese, feta", None),
        ("brie", "Brie", "Cheese, brie", None),
        ("blue-cheese", "Blue cheese", "Cheese, blue", None),
        ("goat-cheese", "Goat cheese, soft", "Cheese, goat, soft type", None),
        ("ricotta", "Ricotta", "Cheese, ricotta, whole milk", None),
        ("cream", "Whipping cream", "Cream, fluid, heavy whipping", (15, "1 tbsp")),
        ("sour-cream", "Sour cream", "Cream, sour, cultured", (12, "1 tbsp")),
        ("butter", "Butter", "Butter, salted", (10, "1 pat")),
        ("ice-cream", "Ice cream, vanilla", "Ice creams, vanilla", (66, "1 scoop")),
        ("whey", "Whey protein powder", {"kcal": 380, "c": 8, "p": 78, "f": 5, "sugar": 5}, (30, "1 scoop")),
    ]),
    ("Beans, soy and lentils", [
        ("tofu", "Tofu, firm", "Tofu, raw, firm, prepared with calcium sulfate", None),
        ("tempeh", "Tempeh", "Tempeh", None),
        ("edamame", "Edamame", "Edamame, frozen, prepared", None),
        ("soy-milk", "Soy milk, unsweetened", "Soymilk (all flavors), unsweetened, with added calcium, vitamins A and D", (250, "1 glass")),
        ("beans", "Kidney beans, cooked", "Beans, kidney, all types, " + BOILED, None),
        ("black-beans", "Black beans, cooked", "Beans, black, " + BOILED, None),
        ("white-beans", "White beans, cooked", "Beans, white, " + BOILED, None),
        ("pinto-beans", "Pinto beans, cooked", "Beans, pinto, " + BOILED, None),
        ("soybeans", "Soybeans, cooked", "Soybeans, mature seeds, cooked, boiled, with salt", None),
        ("baked-beans", "Baked beans, canned", "Beans, baked, canned, with pork", None),
        ("chickpeas", "Chickpeas, cooked", "Chickpeas (garbanzo beans, bengal gram), " + BOILED, None),
        ("lentils", "Lentils, cooked", "Lentils, " + BOILED, None),
        ("split-peas", "Split peas, cooked", "Peas, split, " + BOILED, None),
        ("falafel", "Falafel", "Falafel, home-prepared", (17, "1 piece")),
        ("hummus", "Hummus", "Hummus, commercial", (30, "2 tbsp")),
        ("wheat-gluten", "Wheat gluten (seitan flour)", "Vital wheat gluten", None),
    ]),
    ("Grains, bread and potatoes", [
        ("oats", "Oats, dry", "Cereals, oats, regular and quick, not fortified, dry", (40, "1 portion")),
        ("porridge", "Porridge, made with water", "Cereals, oats, regular and quick, unenriched, cooked with water (includes boiling and microwaving), without salt", None),
        ("rice-white", "White rice, cooked", "Rice, white, long-grain, regular, enriched, cooked", (180, "1 cup")),
        ("rice-brown", "Brown rice, cooked", "Rice, brown, long-grain, cooked (Includes foods for USDA's Food Distribution Program)", (180, "1 cup")),
        ("rice-wild", "Wild rice, cooked", "Wild rice, cooked", None),
        ("pasta", "Pasta, cooked", "Pasta, cooked, enriched, without added salt", (200, "1 plate")),
        ("pasta-wholewheat", "Pasta, wholewheat, cooked", "Pasta, whole-wheat, cooked (Includes foods for USDA's Food Distribution Program)", (200, "1 plate")),
        ("egg-noodles", "Noodles, egg, cooked", "Noodles, egg, enriched, cooked", None),
        ("rice-noodles", "Noodles, rice, cooked", "Rice noodles, cooked", None),
        ("couscous", "Couscous, cooked", "Couscous, cooked", None),
        ("quinoa", "Quinoa, cooked", "Quinoa, cooked", None),
        ("bulgur", "Bulgur, cooked", "Bulgur, cooked", None),
        ("barley", "Pearl barley, cooked", "Barley, pearled, cooked", None),
        ("bread-white", "White bread", "Bread, white, commercially prepared (includes soft bread crumbs)", (30, "1 slice")),
        ("bread-wholemeal", "Wholemeal bread", "Bread, whole-wheat, commercially prepared", (36, "1 slice")),
        ("bread-rye", "Rye bread", "Bread, rye", (32, "1 slice")),
        ("pumpernickel", "Pumpernickel", "Bread, pumpernickel", None),
        ("crispbread", "Crispbread, rye", "Crackers, crispbread, rye", (10, "1 piece")),
        ("bagel", "Bagel, plain", "Bagels, plain, enriched, with calcium propionate (includes onion, poppy, sesame)", (100, "1 bagel")),
        ("burger-bun", "Burger bun", "Rolls, hamburger or hotdog, plain", (44, "1 bun")),
        ("pita", "Pita bread", "Bread, pita, white, enriched", (60, "1 pita")),
        ("naan", "Naan", "Bread, naan, plain, commercially prepared, refrigerated", (90, "1 naan")),
        ("croissant", "Croissant, butter", "Croissants, butter", (57, "1 croissant")),
        ("tortilla", "Flour tortilla", "Tortillas, ready-to-bake or -fry, flour, shelf stable", (45, "1 wrap")),
        ("tortilla-corn", "Corn tortilla", "Tortillas, ready-to-bake or -fry, corn", None),
        ("pancakes", "Pancakes", "Pancakes, plain, prepared from recipe", None),
        ("waffles", "Waffles", "Waffles, plain, prepared from recipe", None),
        ("flour", "Wheat flour, white", "Wheat flour, white, all-purpose, enriched, unbleached", None),
        ("flour-wholemeal", "Wheat flour, wholemeal", "Wheat flour, whole-grain (Includes foods for USDA's Food Distribution Program)", None),
        ("granola", "Granola", "Cereals ready-to-eat, granola, homemade", (50, "1 portion")),
        ("cornflakes", "Cornflakes", "Cereals ready-to-eat, RALSTON Corn Flakes", (30, "1 bowl")),
        ("bran-flakes", "Bran flakes", "Cereals ready-to-eat, POST Bran Flakes", (30, "1 bowl")),
        ("cheerios", "Cheerios", "Cereals ready-to-eat, GENERAL MILLS, CHEERIOS", (28, "1 bowl")),
        ("potato", "Potato, boiled", "Potatoes, boiled, cooked without skin, flesh, without salt", (170, "1 medium")),
        ("potato-baked", "Potato, baked with skin", "Potatoes, white, flesh and skin, baked", (170, "1 medium")),
        ("mashed-potato", "Mashed potato", "Potatoes, mashed, home-prepared, whole milk and butter added", None),
        ("sweet-potato", "Sweet potato, baked", "Sweet potato, cooked, baked in skin, flesh, without salt", (150, "1 medium")),
        ("fries", "French fries", "Fast foods, potato, french fried in vegetable oil", (117, "1 medium portion")),
    ]),
    ("Vegetables", [
        ("broccoli", "Broccoli", "Broccoli, raw", None),
        ("broccoli-boiled", "Broccoli, boiled", "Broccoli, " + DRAINED, None),
        ("cauliflower", "Cauliflower", "Cauliflower, raw", None),
        ("brussels-sprouts", "Brussels sprouts, boiled", "Brussels sprouts, " + DRAINED, None),
        ("cabbage", "Cabbage, white", "Cabbage, raw", None),
        ("red-cabbage", "Cabbage, red", "Cabbage, red, raw", None),
        ("kale", "Kale", "Kale, raw", None),
        ("spinach", "Spinach", "Spinach, raw", None),
        ("spinach-boiled", "Spinach, boiled", "Spinach, " + DRAINED, None),
        ("salad", "Mixed salad leaves", {"kcal": 17, "c": 3.3, "p": 1.2, "f": 0.2, "fiber": 2.1}, None),
        ("lettuce", "Lettuce, iceberg", "Lettuce, iceberg (includes crisphead types), raw", None),
        ("romaine", "Lettuce, romaine", "Lettuce, cos or romaine, raw", None),
        ("rocket", "Rocket (arugula)", "Arugula, raw", None),
        ("tomato", "Tomato", "Tomatoes, red, ripe, raw, year round average", (123, "1 medium")),
        ("cucumber", "Cucumber", "Cucumber, with peel, raw", None),
        ("carrot", "Carrot", "Carrots, raw", (61, "1 medium")),
        ("carrot-boiled", "Carrot, boiled", "Carrots, " + DRAINED, None),
        ("peppers", "Bell pepper", "Peppers, sweet, red, raw", (120, "1 pepper")),
        ("peppers-green", "Bell pepper, green", "Peppers, sweet, green, raw", (120, "1 pepper")),
        ("chili", "Chilli pepper", "Peppers, hot chili, red, raw", (45, "1 chilli")),
        ("onion", "Onion", "Onions, raw", (110, "1 medium")),
        ("spring-onion", "Spring onion", "Onions, spring or scallions (includes tops and bulb), raw", None),
        ("leek", "Leek", "Leeks, (bulb and lower leaf-portion), raw", None),
        ("garlic", "Garlic", "Garlic, raw", (3, "1 clove")),
        ("mushrooms", "Mushrooms", "Mushrooms, white, raw", None),
        ("courgette", "Courgette (zucchini)", "Squash, summer, zucchini, includes skin, raw", None),
        ("aubergine", "Aubergine (eggplant), boiled", "Eggplant, " + DRAINED, None),
        ("asparagus", "Asparagus, boiled", "Asparagus, cooked, boiled, drained", None),
        ("green-beans", "Green beans, boiled", "Beans, snap, green, " + DRAINED, None),
        ("peas", "Green peas, boiled", "Peas, green, " + DRAINED, None),
        ("sweetcorn", "Sweetcorn, boiled", "Corn, sweet, yellow, " + DRAINED, None),
        ("beetroot", "Beetroot, boiled", "Beets, cooked, boiled, drained", None),
        ("celery", "Celery", "Celery, raw", None),
        ("radish", "Radishes", "Radishes, raw", None),
        ("fennel", "Fennel", "Fennel, bulb, raw", None),
        ("kohlrabi", "Kohlrabi", "Kohlrabi, raw", None),
        ("pumpkin", "Pumpkin, boiled", "Pumpkin, " + DRAINED, None),
        ("butternut", "Butternut squash, baked", "Squash, winter, butternut, cooked, baked, without salt", None),
        ("parsnip", "Parsnip, boiled", "Parsnips, " + DRAINED, None),
        ("artichoke", "Artichoke, boiled", "Artichokes, (globe or french), " + DRAINED, None),
        ("sauerkraut", "Sauerkraut", "Sauerkraut, canned, solids and liquids", None),
        ("pickles", "Dill pickles", "Pickles, cucumber, dill or kosher dill", (35, "1 spear")),
        ("olives", "Olives, black", "Olives, ripe, canned (small-extra large)", None),
        ("olives-green", "Olives, green", "Olives, pickled, canned or bottled, green", None),
    ]),
    ("Fruit", [
        ("banana", "Banana", "Bananas, raw", (118, "1 medium")),
        ("apple", "Apple", "Apples, raw, with skin (Includes foods for USDA's Food Distribution Program)", (182, "1 medium")),
        ("pear", "Pear", "Pears, raw", (178, "1 medium")),
        ("orange", "Orange", "Oranges, raw, all commercial varieties", (131, "1 medium")),
        ("tangerine", "Tangerine", "Tangerines, (mandarin oranges), raw", (88, "1 medium")),
        ("grapefruit", "Grapefruit", "Grapefruit, raw, pink and red, all areas", None),
        ("lemon", "Lemon", "Lemons, raw, without peel", None),
        ("lime", "Lime", "Limes, raw", (67, "1 lime")),
        ("peach", "Peach", "Peaches, yellow, raw", (150, "1 medium")),
        ("nectarine", "Nectarine", "Nectarines, raw", (142, "1 medium")),
        ("plum", "Plum", "Plums, raw", (66, "1 plum")),
        ("apricot", "Apricot", "Apricots, raw", (35, "1 apricot")),
        ("cherries", "Cherries", "Cherries, sweet, raw", None),
        ("grapes", "Grapes", "Grapes, red or green (European type, such as Thompson seedless), raw", None),
        ("strawberries", "Strawberries", "Strawberries, raw", None),
        ("raspberries", "Raspberries", "Raspberries, raw", None),
        ("blueberries", "Blueberries", "Blueberries, raw", (75, "1 handful")),
        ("blackberries", "Blackberries", "Blackberries, raw", None),
        ("blackcurrants", "Blackcurrants", "Currants, european black, raw", None),
        ("gooseberries", "Gooseberries", "Gooseberries, raw", None),
        ("rhubarb", "Rhubarb", "Rhubarb, raw", None),
        ("pineapple", "Pineapple", "Pineapple, raw, all varieties", None),
        ("mango", "Mango", "Mangos, raw", None),
        ("papaya", "Papaya", "Papayas, raw", None),
        ("kiwi", "Kiwi", "Kiwifruit, green, raw", (75, "1 kiwi")),
        ("pomegranate", "Pomegranate", "Pomegranates, raw", None),
        ("watermelon", "Watermelon", "Watermelon, raw", None),
        ("cantaloupe", "Cantaloupe melon", "Melons, cantaloupe, raw", None),
        ("honeydew", "Honeydew melon", "Melons, honeydew, raw", None),
        ("figs", "Figs, fresh", "Figs, raw", (64, "1 fig")),
        ("avocado", "Avocado", "Avocados, raw, all commercial varieties", (150, "1 avocado")),
        ("dates", "Dates, medjool", "Dates, medjool", (24, "1 date")),
        ("raisins", "Raisins", "Raisins, dark, seedless (Includes foods for USDA's Food Distribution Program)", None),
        ("dried-apricots", "Dried apricots", "Apricots, dried, sulfured, uncooked", None),
        ("prunes", "Prunes", "Plums, dried (prunes), uncooked", None),
        ("dried-figs", "Dried figs", "Figs, dried, uncooked", None),
        ("dried-cranberries", "Dried cranberries", "Cranberries, dried, sweetened (Includes foods for USDA's Food Distribution Program)", (40, "1 handful")),
        ("applesauce", "Apple sauce, unsweetened", "Applesauce, canned, unsweetened, without added ascorbic acid (Includes foods for USDA's Food Distribution Program)", None),
    ]),
    ("Nuts and seeds", [
        ("almonds", "Almonds", NUTS + "almonds", (28, "1 handful")),
        ("walnuts", "Walnuts", NUTS + "walnuts, english", (28, "1 handful")),
        ("cashews", "Cashews, roasted", NUTS + "cashew nuts, dry roasted, without salt added", (28, "1 handful")),
        ("pistachios", "Pistachios, roasted", NUTS + "pistachio nuts, dry roasted, without salt added", (28, "1 handful")),
        ("hazelnuts", "Hazelnuts", NUTS + "hazelnuts or filberts", (28, "1 handful")),
        ("pecans", "Pecans", NUTS + "pecans", (28, "1 handful")),
        ("macadamias", "Macadamias, roasted", NUTS + "macadamia nuts, dry roasted, without salt added", (28, "1 handful")),
        ("brazil-nuts", "Brazil nuts", NUTS + "brazilnuts, dried, unblanched", (28, "1 handful")),
        ("pine-nuts", "Pine nuts", NUTS + "pine nuts, dried", None),
        ("peanuts", "Peanuts, roasted and salted", "Peanuts, all types, dry-roasted, with salt", (28, "1 handful")),
        ("coconut", "Coconut, fresh", NUTS + "coconut meat, raw", None),
        ("coconut-milk", "Coconut milk, canned", NUTS + "coconut milk, canned (liquid expressed from grated meat and water)", None),
        ("chia", "Chia seeds", "Seeds, chia seeds, dried", (12, "1 tbsp")),
        ("flaxseed", "Flaxseed", "Seeds, flaxseed", (10, "1 tbsp")),
        ("pumpkin-seeds", "Pumpkin seeds", "Seeds, pumpkin and squash seed kernels, dried", (15, "1 tbsp")),
        ("sunflower-seeds", "Sunflower seeds, roasted", "Seeds, sunflower seed kernels, dry roasted, without salt", (15, "1 tbsp")),
        ("sesame-seeds", "Sesame seeds", "Seeds, sesame seeds, whole, dried", (9, "1 tbsp")),
        ("peanut-butter", "Peanut butter", "Peanut Butter, smooth (Includes foods for USDA's Food Distribution Program)", (16, "1 tbsp")),
        ("almond-butter", "Almond butter", NUTS + "almond butter, plain, without salt added", (16, "1 tbsp")),
        ("tahini", "Tahini", "Seeds, sesame butter, tahini, from roasted and toasted kernels (most common type)", (15, "1 tbsp")),
    ]),
    ("Oils, sauces and spreads", [
        ("olive-oil", "Olive oil", "Oil, olive, salad or cooking", (14, "1 tbsp")),
        ("rapeseed-oil", "Rapeseed (canola) oil", "Oil, canola", (14, "1 tbsp")),
        ("sunflower-oil", "Sunflower oil", "Oil, sunflower, linoleic, (approx. 65%)", (14, "1 tbsp")),
        ("coconut-oil", "Coconut oil", "Oil, coconut", (14, "1 tbsp")),
        ("sesame-oil", "Sesame oil", "Oil, sesame, salad or cooking", (14, "1 tbsp")),
        ("margarine", "Margarine", "Margarine, regular, 80% fat, composite, tub, with salt", (14, "1 tbsp")),
        ("lard", "Lard", "Lard", (13, "1 tbsp")),
        ("mayonnaise", "Mayonnaise", "Salad dressing, mayonnaise, regular", (14, "1 tbsp")),
        ("mayonnaise-light", "Mayonnaise, light", "Salad dressing, mayonnaise, light", (15, "1 tbsp")),
        ("italian-dressing", "Italian dressing", "Salad dressing, italian dressing, commercial, regular", (15, "1 tbsp")),
        ("ketchup", "Ketchup", "Catsup", (17, "1 tbsp")),
        ("mustard", "Mustard", "Mustard, prepared, yellow", (5, "1 tsp")),
        ("soy-sauce", "Soy sauce", "Soy sauce made from soy and wheat (shoyu)", (16, "1 tbsp")),
        ("pesto", "Pesto", "Sauce, pesto, ready-to-serve, refrigerated", (30, "2 tbsp")),
        ("salsa", "Salsa", "Sauce, salsa, ready-to-serve", (36, "2 tbsp")),
        ("tomato-sauce", "Tomato sauce, canned", "Tomato products, canned, sauce", None),
        ("tomato-paste", "Tomato paste", "Tomato products, canned, paste, without salt added (Includes foods for USDA's Food Distribution Program)", (16, "1 tbsp")),
    ]),
    ("Sweets and snacks", [
        ("sugar", "Sugar, white", "Sugars, granulated", (4, "1 tsp")),
        ("sugar-brown", "Sugar, brown", "Sugars, brown", (4, "1 tsp")),
        ("honey", "Honey", "Honey", (21, "1 tbsp")),
        ("maple-syrup", "Maple syrup", "Syrups, maple", (20, "1 tbsp")),
        ("jam", "Jam", "Jams and preserves", (20, "1 tbsp")),
        ("chocolate-spread", "Chocolate hazelnut spread", "Chocolate-flavored hazelnut spread", (19, "1 tbsp")),
        ("dark-chocolate", "Dark chocolate 70%", "Chocolate, dark, 70-85% cacao solids", (20, "2 squares")),
        ("milk-chocolate", "Milk chocolate", "Candies, milk chocolate", (40, "1 bar")),
        ("white-chocolate", "White chocolate", "Candies, white chocolate", None),
        ("gumdrops", "Fruit gums", "Candies, gumdrops, starch jelly pieces", None),
        ("cookies", "Chocolate chip cookie", "Cookies, chocolate chip, commercially prepared, regular, higher fat, enriched", (13, "1 cookie")),
        ("brownie", "Brownie", "Cookies, brownies, commercially prepared", None),
        ("cheesecake", "Cheesecake", "Cake, cheesecake, commercially prepared", None),
        ("doughnut", "Doughnut, glazed", "Doughnuts, yeast-leavened, glazed, enriched (includes honey buns)", None),
        ("danish", "Danish pastry, cinnamon", "Danish pastry, cinnamon, enriched", None),
        ("granola-bar", "Granola bar", "Snacks, granola bars, hard, plain", (21, "1 bar")),
        ("crisps", "Crisps (potato chips)", "Snacks, potato chips, plain, salted", (28, "1 small bag")),
        ("tortilla-chips", "Tortilla chips", "Tortilla chips, yellow, plain, salted", None),
        ("popcorn", "Popcorn, air-popped", "Snacks, popcorn, air-popped", None),
        ("pretzels", "Pretzels", "Snacks, pretzels, hard, plain, salted", None),
        ("saltines", "Crackers, saltine", "Crackers, saltines (includes oyster, soda, soup)", None),
    ]),
    ("Drinks", [
        ("coffee", "Coffee, black", "Beverages, coffee, brewed, prepared with tap water", (250, "1 cup")),
        ("coffee-latte", "Latte", {"kcal": 54, "c": 4.6, "p": 3.3, "f": 2.6, "sugar": 4.6}, (350, "1 grande")),
        ("tea", "Tea, black", "Beverages, tea, black, brewed, prepared with tap water", (250, "1 cup")),
        ("tea-green", "Tea, green", "Beverages, tea, green, brewed, regular", (250, "1 cup")),
        ("almond-milk", "Almond milk, unsweetened", "Beverages, almond milk, unsweetened, shelf stable", (250, "1 glass")),
        ("orange-juice", "Orange juice", "Orange juice, chilled, includes from concentrate", (250, "1 glass")),
        ("apple-juice", "Apple juice", "Apple juice, canned or bottled, unsweetened, without added ascorbic acid", (250, "1 glass")),
        ("carrot-juice", "Carrot juice", "Carrot juice, canned", (250, "1 glass")),
        ("tomato-juice", "Tomato juice", "Tomato juice, canned, with salt added", (250, "1 glass")),
        ("cranberry-juice", "Cranberry juice cocktail", "Cranberry juice cocktail, bottled", (250, "1 glass")),
        ("cola", "Cola", "Beverages, carbonated, cola, regular", (330, "1 can")),
        ("cola-diet", "Cola, diet", "Beverages, carbonated, low calorie, cola or pepper-type, with aspartame, contains caffeine", (330, "1 can")),
        ("lemon-lime", "Lemon-lime soda", "Beverages, carbonated, lemon-lime soda, no caffeine", (330, "1 can")),
        ("energy-drink", "Energy drink", "Beverages, Energy drink, RED BULL", (250, "1 can")),
        ("beer", "Beer", "Alcoholic beverage, beer, regular, all", (500, "1 pint")),
        ("beer-light", "Beer, light", "Alcoholic beverage, beer, light", (500, "1 pint")),
        ("wine-red", "Red wine", "Alcoholic beverage, wine, table, red", (150, "1 glass")),
        ("wine-white", "White wine", "Alcoholic beverage, wine, table, white", (150, "1 glass")),
        ("spirits", "Spirits, 40%", "Alcoholic beverage, distilled, all (gin, rum, vodka, whiskey) 80 proof", (40, "1 shot")),
        ("coffee-liqueur", "Coffee liqueur", "Alcoholic beverage, liqueur, coffee, 53 proof", (40, "1 shot")),
    ]),
    ("Ready meals", [
        ("pizza", "Pizza, cheese", "Fast Food, Pizza Chain, 14\" pizza, cheese topping, regular crust", (107, "1 slice")),
        ("pizza-pepperoni", "Pizza, pepperoni", "PIZZA HUT 14\" Pepperoni Pizza, Pan Crust", (113, "1 slice")),
        ("burger", "Hamburger", "Fast foods, hamburger; single, regular patty; plain", (110, "1 burger")),
        ("burrito", "Burrito, beef and bean", "Fast foods, burrito, with beans and beef", (241, "1 burrito")),
        ("taco", "Taco, beef, soft", "Fast foods, taco with beef, cheese and lettuce, soft", (102, "1 taco")),
        ("chicken-nuggets", "Chicken nuggets", "Chicken, nuggets, white meat, precooked, frozen, not reheated", None),
        ("lasagne", "Lasagne with meat", "Lasagna with meat sauce, frozen, prepared", None),
        ("mac-cheese", "Macaroni and cheese", "Macaroni and cheese, box mix with cheese sauce, prepared", None),
        ("chili-con-carne", "Chilli con carne", "Chili con carne with beans, canned entree", None),
        ("potato-salad", "Potato salad", "Potato salad, home-prepared", None),
        ("tuna-salad", "Tuna salad", FISH + "tuna salad", None),
        ("tomato-soup", "Tomato soup", "Soup, tomato, canned, prepared with equal volume water, commercial", (248, "1 bowl")),
        ("lentil-soup", "Lentil soup with ham", "Soup, lentil with ham, canned, ready-to-serve", (248, "1 bowl")),
    ]),
]


def read_usda(folder):
    """Returns {description: {nutrient key: value per 100 g}} for the whole data set."""
    with open(folder / "food.csv", newline="") as file:
        ids = {row["description"]: row["fdc_id"] for row in csv.DictReader(file)}
    keys = {nutrient_id: key for key, nutrient_id in NUTRIENTS.items()}
    values = {}
    with open(folder / "food_nutrient.csv", newline="") as file:
        for row in csv.DictReader(file):
            key = keys.get(row["nutrient_id"])
            if key:
                value = float(row["amount"])
                values.setdefault(row["fdc_id"], {})[key] = value / 1000 if key == "sodium" else value
    return {description: values.get(fdc_id, {}) for description, fdc_id in ids.items()}


def number(value):
    """A Swift literal without a trailing ".0"."""
    return f"{round(value, 3):g}"


def swift_item(food_id, name, values, serving):
    arguments = [f'"{food_id}"', f'"{name}"', number(values["kcal"])]
    arguments += [f"{key}: {number(values[key])}" for key in ("c", "p", "f")]
    arguments += [f"{key}: {number(values[key])}" for key in ("fiber", "sugar", "sat", "sodium") if key in values]
    if serving:
        arguments.append(f'serving: ({number(serving[0])}, "{serving[1]}")')
    return f"        item({', '.join(arguments)}),"


def main(folder):
    usda = read_usda(folder)
    errors, lines, ids = [], [], set()
    for title, foods in SECTIONS:
        lines.append(f'        Section(title: "{title}", foods: [')
        for food_id, name, source, serving in foods:
            values = source if isinstance(source, dict) else usda.get(source)
            if food_id in ids:
                errors.append(f"{food_id}: id used twice")
            ids.add(food_id)
            if values is None:
                errors.append(f"{food_id}: no USDA food called {source!r}")
            elif missing := [key for key in REQUIRED if key not in values]:
                errors.append(f"{food_id}: USDA lists no {', '.join(missing)}")
            else:
                lines.append("    " + swift_item(food_id, name, values, serving))
        lines.append("        ]),")
    if errors:
        sys.exit("\n".join(errors))
    OUTPUT.write_text("\n".join([
        "// Generated by scripts/foods/catalog.py. Do not edit by hand.",
        "// Per 100 g from USDA FoodData Central, SR Legacy (April 2018, public domain).",
        "",
        "extension CommonFoods {",
        "    public static let sections: [Section] = [",
        *lines,
        "    ]",
        "}",
        "",
    ]))
    print(f"{len(ids)} foods in {len(SECTIONS)} sections -> {OUTPUT}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(pathlib.Path(sys.argv[1]))
