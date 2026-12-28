class_name Catalog
extends RefCounted
## Static data: filler shelf products with realistic price/volume, plus
## keyword -> package-shape heuristics used to validate AI output.

const CATEGORIES := ["box", "sneaker", "can", "bottle", "bag", "bar", "tube", "jar", "fruit"]

const TYPICAL_VOLUME := {
	"box": 1.5, "sneaker": 4.5, "can": 0.33, "bottle": 0.9, "bag": 0.35,
	"bar": 0.15, "tube": 0.15, "jar": 0.4, "fruit": 2.0,
}

# Ordered: first matching keyword group wins.
const KEYWORDS := [
	["fruit", ["watermelon", "melon", "banana", "apple", "orange", "mango", "pineapple", "grape", "strawberry", "avocado", "lemon", "peach", "pear", "kiwi", "coconut", "fruit", "pumpkin", "tomato", "cabbage", "lettuce", "berry"]],
	["sneaker", ["shoe", "sneaker", "boot", "sandal", "slipper", "heel", "runner", "trainer", "footwear"]],
	["can", [" can", "soda", " cola", "energy drink", "beer", "soft drink", "sparkling drink", "canned"]],
	["bar", ["chocolate", "candy bar", "protein bar", "candy", "gum", "butter stick"]],
	["tube", ["toothpaste", "cream", "lotion", "cosmetic", "paste", "balm"]],
	["jar", ["jam", "honey", "pickle", "peanut butter", "coffee", "spice", "saffron", "vitamin", "supplement", "matcha", "tea leaves"]],
	["bag", ["chips", "crisps", "snack", "popcorn", "flour", "rice"]],
	["bottle", ["water", "juice", "milk", "perfume", "fragrance", "cologne", "shampoo", "wine", "oil", "detergent", "soap", "soda bottle", "drink"]],
	["box", ["cereal", "headphone", "headset", "earbud", "laptop", "phone", "tv", "toy", "game", "pizza", "cake", "cookie", "console", "camera", "watch", "tablet", "monitor", "speaker", "cooker", "blender", "toaster"]],
]

# Shelf filler items: realistic retail price ($) and cart volume (L, packaging included).
const FILLER := [
	{"name": "Corn Flakes", "brand": "MorningCo", "category": "box", "color": "#f2c14e", "price": 4.29, "volume_l": 1.6, "slogan": "Start crunchy."},
	{"name": "Sparkling Water 6pk", "brand": "AquaPop", "category": "bottle", "color": "#6ec6ff", "price": 4.50, "volume_l": 4.5, "slogan": "Fizz the day."},
	{"name": "Cola Classic 2L", "brand": "FizzUp", "category": "bottle", "color": "#d32f2f", "price": 2.80, "volume_l": 2.1, "slogan": "Big fizz, small bill."},
	{"name": "Energy Can", "brand": "KickCan", "category": "can", "color": "#ffd23f", "price": 1.90, "volume_l": 0.33, "slogan": "Tiny engine."},
	{"name": "Potato Chips", "brand": "Crispo", "category": "bag", "color": "#ffb300", "price": 3.49, "volume_l": 0.35, "slogan": "Mostly air."},
	{"name": "Tortilla Chips", "brand": "Crispo", "category": "bag", "color": "#ff8f00", "price": 4.20, "volume_l": 0.45, "slogan": "Crunch louder."},
	{"name": "Milk Chocolate", "brand": "CocoaLane", "category": "bar", "color": "#6d4c41", "price": 3.20, "volume_l": 0.15, "slogan": "Sweet break."},
	{"name": "Protein Bar", "brand": "IronBite", "category": "bar", "color": "#8d6e63", "price": 2.80, "volume_l": 0.08, "slogan": "Gym in a wrapper."},
	{"name": "Toothpaste", "brand": "MintGuard", "category": "tube", "color": "#26c6da", "price": 4.50, "volume_l": 0.15, "slogan": "Smile wide."},
	{"name": "Shampoo", "brand": "FoamTheory", "category": "bottle", "color": "#7e57c2", "price": 7.99, "volume_l": 0.6, "slogan": "Squeaky clean."},
	{"name": "Olive Oil", "brand": "GoldenGrove", "category": "bottle", "color": "#c0a020", "price": 14.99, "volume_l": 1.0, "slogan": "Liquid gold."},
	{"name": "Instant Coffee", "brand": "JavaJump", "category": "jar", "color": "#4e342e", "price": 11.50, "volume_l": 0.4, "slogan": "Wake up fast."},
	{"name": "Strawberry Jam", "brand": "BerryGood", "category": "jar", "color": "#e91e63", "price": 5.40, "volume_l": 0.5, "slogan": "Spread the joy."},
	{"name": "Honey Pot", "brand": "BeeLine", "category": "jar", "color": "#ffb300", "price": 9.80, "volume_l": 0.5, "slogan": "Sticky gold."},
	{"name": "Pasta 500g", "brand": "NonnaBox", "category": "box", "color": "#f5deb3", "price": 2.60, "volume_l": 0.6, "slogan": "Dinner solved."},
	{"name": "Cereal Bars 6pk", "brand": "MorningCo", "category": "box", "color": "#ffa726", "price": 5.99, "volume_l": 0.9, "slogan": "Six little lies."},
	{"name": "Toothbrush 4pk", "brand": "MintGuard", "category": "tube", "color": "#4dd0e1", "price": 6.50, "volume_l": 0.2, "slogan": "Four fresh starts."},
	{"name": "Dish Soap", "brand": "SparkleMax", "category": "bottle", "color": "#00acc1", "price": 3.80, "volume_l": 0.9, "slogan": "Bubble power."},
	{"name": "Laundry Pods", "brand": "SparkleMax", "category": "box", "color": "#42a5f5", "price": 12.99, "volume_l": 1.4, "slogan": "Clean in a pop."},
	{"name": "Paper Towels", "brand": "SoftNest", "category": "box", "color": "#eceff1", "price": 3.20, "volume_l": 3.0, "slogan": "Big and soft."},
	{"name": "Watermelon", "brand": "FarmFresh", "category": "fruit", "color": "#2e7d32", "price": 5.99, "volume_l": 6.0, "slogan": "Summer in a ball."},
	{"name": "Bananas", "brand": "FarmFresh", "category": "fruit", "color": "#fdd835", "price": 1.80, "volume_l": 1.5, "slogan": "Nature's snack.", "model": "res://assets/models/bananas/bananas.gltf", "model_h": 0.26},
	{"name": "Mango", "brand": "FarmFresh", "category": "fruit", "color": "#ff9800", "price": 2.50, "volume_l": 1.0, "slogan": "Tropical gold."},
	{"name": "Apples 1kg", "brand": "FarmFresh", "category": "fruit", "color": "#e53935", "price": 2.99, "volume_l": 1.2, "slogan": "One a day.", "model": "res://assets/models/food_apple_01/food_apple_01.gltf", "model_h": 0.12},
	{"name": "Asian Pears", "brand": "FarmFresh", "category": "fruit", "color": "#cddc39", "price": 4.20, "volume_l": 1.4, "slogan": "Crisp and round.", "model": "res://assets/models/food_pears_asian_01/food_pears_asian_01.gltf", "model_h": 0.15},
	{"name": "Pomegranate", "brand": "FarmFresh", "category": "fruit", "color": "#b71c1c", "price": 3.60, "volume_l": 0.9, "slogan": "Jewel box.", "model": "res://assets/models/food_pomegranate_01/food_pomegranate_01.gltf", "model_h": 0.13},
	{"name": "Limes 500g", "brand": "FarmFresh", "category": "fruit", "color": "#7cb342", "price": 2.40, "volume_l": 0.6, "slogan": "Sour power.", "model": "res://assets/models/food_lime_01/food_lime_01.gltf", "model_h": 0.10},
	{"name": "Kiwi 6pk", "brand": "FarmFresh", "category": "fruit", "color": "#8bc34a", "price": 3.10, "volume_l": 0.7, "slogan": "Fuzzy inside.", "model": "res://assets/models/food_kiwi_01/food_kiwi_01.gltf", "model_h": 0.10},
	{"name": "Avocado", "brand": "FarmFresh", "category": "fruit", "color": "#33691e", "price": 2.20, "volume_l": 0.4, "slogan": "Toast's best friend.", "model": "res://assets/models/food_avocado_01/food_avocado_01.gltf", "model_h": 0.12},
	{"name": "Lemons 500g", "brand": "FarmFresh", "category": "fruit", "color": "#fdd835", "price": 2.10, "volume_l": 0.6, "slogan": "Yellow zing.", "model": "res://assets/models/lemon/lemon.gltf", "model_h": 0.11},
	{"name": "Croissants 4pk", "brand": "BakeHouse", "category": "box", "color": "#d7a04a", "price": 4.80, "volume_l": 0.8, "slogan": "Butter layers.", "model": "res://assets/models/croissant/croissant.gltf", "model_h": 0.12},
	{"name": "Burger Buns 6pk", "brand": "BakeHouse", "category": "box", "color": "#e0b060", "price": 3.40, "volume_l": 0.9, "slogan": "Ready for patties.", "model": "res://assets/models/hamburger_buns/hamburger_buns.gltf", "model_h": 0.18},
	{"name": "Carrot Cake", "brand": "BakeHouse", "category": "box", "color": "#e08a3c", "price": 8.90, "volume_l": 1.3, "slogan": "Counts as salad.", "model": "res://assets/models/carrot_cake/carrot_cake.gltf", "model_h": 0.22},
	{"name": "Choco Berry Cake", "brand": "BakeHouse", "category": "box", "color": "#8e4a4a", "price": 11.50, "volume_l": 1.4, "slogan": "Celebrate Tuesday.", "model": "res://assets/models/strawberry_chocolate_cake/strawberry_chocolate_cake.gltf", "model_h": 0.24},
	{"name": "Sweet Potatoes", "brand": "FarmFresh", "category": "fruit", "color": "#b05a3c", "price": 3.30, "volume_l": 1.1, "slogan": "Roast me.", "model": "res://assets/models/sweet_potato/sweet_potato.gltf", "model_h": 0.16},
	{"name": "Yellow Onions", "brand": "FarmFresh", "category": "fruit", "color": "#d9a441", "price": 2.10, "volume_l": 1.1, "slogan": "Makes you cry.", "model": "res://assets/models/yellow_onion/yellow_onion.gltf", "model_h": 0.12},
	{"name": "Ration Pack", "brand": "SurvivalCo", "category": "box", "color": "#6d7a52", "price": 9.99, "volume_l": 1.8, "slogan": "Just in case.", "model": "res://assets/models/long_life_food/long_life_food.gltf", "model_h": 0.30},
	{"name": "Canned Feast 3pk", "brand": "SurvivalCo", "category": "box", "color": "#9aa4ad", "price": 6.50, "volume_l": 1.0, "slogan": "Open and hope.", "model": "res://assets/models/russian_food_cans_01/russian_food_cans_01.gltf", "model_h": 0.20},
	{"name": "Bath Bombs", "brand": "FoamTheory", "category": "jar", "color": "#ab47bc", "price": 8.50, "volume_l": 0.4, "slogan": "Fizzy feelings."},
	{"name": "Razor Blades 5pk", "brand": "SharpEdge", "category": "box", "color": "#546e7a", "price": 16.99, "volume_l": 0.25, "slogan": "Smooth operator."},
	{"name": "Saffron 2g", "brand": "GoldenGrove", "category": "jar", "color": "#ff5252", "price": 12.00, "volume_l": 0.05, "slogan": "Red gold."},
	{"name": "Vitamin C 60pk", "brand": "IronBite", "category": "jar", "color": "#ff7043", "price": 9.99, "volume_l": 0.25, "slogan": "Cold season shield."},
	{"name": "Matcha Tin", "brand": "JavaJump", "category": "jar", "color": "#66bb6a", "price": 13.50, "volume_l": 0.2, "slogan": "Green zen."},
]


## Best package shape for a request/name; returns "" when nothing matches.
static func heuristic(text: String) -> String:
	var t := " " + text.to_lower() + " "
	for entry in KEYWORDS:
		var cat: String = entry[0]
		for kw in entry[1]:
			if t.contains(str(kw)):
				return cat
	return ""


## Decide the final package shape: strong keyword match from the request first,
## then the AI's own category if valid, then keywords from the product name, else box.
static func category_for(request: String, ai_category: String = "", name: String = "") -> String:
	var by_req := heuristic(request)
	if by_req != "":
		return by_req
	var ai := ai_category.to_lower().strip_edges()
	if CATEGORIES.has(ai):
		return ai
	var by_name := heuristic(name)
	if by_name != "":
		return by_name
	return "box"
