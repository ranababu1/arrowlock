class_name SeededRng
extends RefCounted
## Small deterministic PRNG (SplitMix64) that gives the same numbers on every
## device and Godot version. Tournaments must not use Godot's global RNG: two
## phones with the same seed have to build the same levels.
##
## A tournament seed is 64 lowercase hex characters (HMAC-SHA256 from the
## server). The state is taken from the first 16 hex chars as one 64-bit
## integer (see `state_from_seed`).

## SplitMix64 constants as signed 64-bit values (GDScript ints wrap on overflow).
const GAMMA := -7046029254386353131  # 0x9E3779B97F4A7C15
const MIX1 := -4658895280553007687  # 0xBF58476D1CE4E5B9
const MIX2 := -7723592293110705685  # 0x94D049BB133111EB

var _state: int = 0


func _init(state: int = 0) -> void:
	_state = state


## A generator seeded from a tournament seed string.
static func from_seed(seed_hex: String) -> SeededRng:
	return SeededRng.new(state_from_seed(seed_hex))


## First 16 hex chars as a 64-bit integer, parsed by hand so values above
## 2^63 wrap instead of clamping. Returns 0 for non-hex input.
static func state_from_seed(seed_hex: String) -> int:
	var value := 0
	for i in mini(16, seed_hex.length()):
		var digit := "0123456789abcdef".find(seed_hex[i].to_lower())
		if digit < 0:
			return 0
		value = (value << 4) | digit
	return value


## True for a 64-character lowercase hex string.
static func is_valid_seed(seed_hex: String) -> bool:
	if seed_hex.length() != 64:
		return false
	for i in 64:
		if "0123456789abcdef".find(seed_hex[i]) < 0:
			return false
	return true


## Logical (not arithmetic) right shift.
static func _lsr(x: int, n: int) -> int:
	return (x >> n) & ((1 << (64 - n)) - 1)


## Next 63 random bits (never negative).
func next_int() -> int:
	_state += GAMMA
	var z := _state
	z = (z ^ _lsr(z, 30)) * MIX1
	z = (z ^ _lsr(z, 27)) * MIX2
	z = z ^ _lsr(z, 31)
	return _lsr(z, 1)


## Uniform-ish integer in 0..n-1 (n > 0). The tiny modulo bias is irrelevant
## here; determinism is what matters.
func below(n: int) -> int:
	return next_int() % n


## In-place Fisher-Yates shuffle.
func shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := below(i + 1)
		var swap: Variant = items[i]
		items[i] = items[j]
		items[j] = swap
