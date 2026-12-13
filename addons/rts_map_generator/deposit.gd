extends RefCounted
class_name RTSMapDeposit
## Haritadaki tükenebilir doğal kaynak yatağı.
## Orman, taş ocağı, demir damarı veya altın damarı olabilir.
##
## Stronghold mantığı: kaynak sonsuz değildir. Oduncu ormanı keser, ağaçlar
## tek tek yok olur; taş ocağı ve madenler de yatak tükenince durur.

var kind: String = "tree"        # tree | stone | iron | gold
var position: Vector3 = Vector3.ZERO
var amount: float = 0.0
var capacity: float = 1.0
var radius: float = 3.0
var seed_value: int = 0
var depleted: bool = false
var harvesters: int = 0


func configure(node_kind: String, pos: Vector3, node_amount: float, node_radius: float, node_seed: int) -> void:
	kind = node_kind
	position = pos
	amount = node_amount
	capacity = maxf(node_amount, 0.001)
	radius = node_radius
	seed_value = node_seed


func ratio() -> float:
	return clampf(amount / capacity, 0.0, 1.0)


## Kaynaktan miktar çeker. Gerçekten çekilebilen miktarı döndürür.
func take(requested: float) -> float:
	if depleted or amount <= 0.0:
		return 0.0
	var taken := minf(maxf(requested, 0.0), amount)
	amount -= taken
	if amount <= 0.01:
		amount = 0.0
		depleted = true
	return taken


static func display_name_for(kind: String) -> String:
	match kind:
		"tree":
			return "Orman"
		"stone":
			return "Taş"
		"iron":
			return "Demir"
		"gold":
			return "Altın"
	return "Kaynak"


func display_name() -> String:
	return display_name_for(kind)


func resource_key() -> String:
	match kind:
		"tree":
			return "wood"
		"stone":
			return "stone"
		"iron":
			return "iron"
		"gold":
			return "ore"
	return "wood"
