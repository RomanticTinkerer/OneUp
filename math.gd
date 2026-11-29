class_name Maths
extends RefCounted

## Math engine for One Up. Pure static logic: exact rationals and complex numbers,
## float fallback with "≈", shunting-yard row evaluator, split, merge, and operator presets.

const INT64_MAX: int = 9223372036854775807
const INT64_MIN: int = -9223372036854775807 - 1
## Bigger floats can't be written out and read back, so they count as "too big".
const FLOAT_LIMIT: float = 1e308
const FUNCTIONS: Array = ["√", "abs", "sin", "cos", "tan", "log", "ln"]
const TOO_BIG := "that number is too big"
const TOO_SMALL := "that number is too small"
## Typed name → symbol.
const CONSTANT_NAMES := {"pi": "π", "tau": "τ", "phi": "φ", "e": "e"}

const OPERATORS: Array = [
	{"id": "+", "label": "+", "preset": "counting"},
	{"id": "−", "label": "−", "preset": "counting"},
	{"id": "=", "label": "=", "preset": "counting"},
	{"id": "×", "label": "×", "preset": "times"},
	{"id": "÷", "label": "÷", "preset": "fractions"},
	{"id": "(", "label": "(", "preset": "fractions"},
	{"id": ")", "label": ")", "preset": "fractions"},
	{"id": "^", "label": "^", "preset": "powers"},
	{"id": "√", "label": "√", "preset": "powers"},
	{"id": "%", "label": "%", "preset": "powers"},
	{"id": "π", "label": "π", "preset": "powers"},
	{"id": "τ", "label": "τ", "preset": "powers"},
	{"id": "φ", "label": "φ", "preset": "powers"},
	{"id": "i", "label": "i", "preset": "everything"},
	{"id": "e", "label": "e", "preset": "everything"},
	{"id": "!", "label": "!", "preset": "everything"},
	{"id": "abs", "label": "|x|", "preset": "everything"},
	{"id": "sin", "label": "sin", "preset": "everything"},
	{"id": "cos", "label": "cos", "preset": "everything"},
	{"id": "tan", "label": "tan", "preset": "everything"},
	{"id": "log", "label": "log", "preset": "everything"},
	{"id": "ln", "label": "ln", "preset": "everything"}
]

## Each preset adds to the one before it. max_number 0 means no limit.
const PRESETS: Array = [
	{
		"id": "counting",
		"name": "Counting",
		"ops": ["+", "−", "="],
		"max_number": 20
	},
	{
		"id": "times",
		"name": "Times",
		"ops": ["+", "−", "=", "×"],
		"max_number": 1000
	},
	{
		"id": "fractions",
		"name": "Fractions",
		"ops": ["+", "−", "=", "×", "÷", "(", ")"],
		"max_number": 0
	},
	{
		"id": "powers",
		"name": "Powers",
		"ops": ["+", "−", "=", "×", "÷", "(", ")", "^", "√", "%", "π", "τ", "φ"],
		"max_number": 0
	},
	{
		"id": "everything",
		"name": "Everything",
		"ops": ["+", "−", "=", "×", "÷", "(", ")", "^", "√", "%", "π", "τ", "φ", "i", "e", "!", "abs", "sin", "cos", "tan", "log", "ln"],
		"max_number": 0
	}
]

## {} if there's no preset with this id.
static func preset(id: String) -> Dictionary:
	for p in PRESETS:
		if p["id"] == id:
			return p
	return {}

## The preset's name while the ops are still exactly its set, else "Custom".
static func preset_label(id: String, ops: Array) -> String:
	var p := preset(id)
	if not p.is_empty() and _op_set(ops) == _op_set(p["ops"]):
		return p["name"]
	return "Custom"

## Sorted, without "=" because that one is always on.
static func _op_set(ops: Array) -> Array:
	var out := ops.filter(func(o): return str(o) != "=")
	out.sort()
	return out

static func is_number(token: String) -> bool:
	return _parse_number(token).get("ok", false)

## True for operations that take one number.
static func is_unary(op: String) -> bool:
	return op in FUNCTIONS or op == "!" or op == "%"

## A one-number operation on a number text: {ok, text} or {ok, error}.
static func apply_unary(op: String, text: String) -> Dictionary:
	if not is_unary(op):
		return _fail(_label(op) + " doesn't work on just one number")
	if not is_number(text):
		return _fail(_label(op) + " needs a number")
	return eval_row([text, op] if op in ["!", "%"] else [op, text])

## decimals shows exact fractions as decimals. The stored text stays exact.
static func display(text: String, decimals: bool = false) -> String:
	if text.begins_with("-") or text.begins_with("−"):
		var z := _parse_number(text)
		if z.get("ok", false) and not z.approx and z.re_n == 0 and z.im_n == 0:
			return "0"  # there's no −0
	if not text.begins_with("≈"):
		return _display_decimal(text) if decimals else text
	var p = _parse_number(text)
	if not p.get("ok", false):
		return text
	if not p.approx:
		return _format_value(p)
	var re_f: float = p.re
	var im_f: float = p.im
	var re_str = _format_sig_figs(re_f, 6)
	if im_f == 0.0:
		return "≈" + re_str
	var im_abs = abs(im_f)
	var im_str = _format_sig_figs(im_abs, 6)
	var im_part = "i" if im_abs == 1.0 else (im_str + "i")
	if re_f == 0.0:
		if im_f == 1.0: return "≈i"
		if im_f == -1.0: return "≈-i"
		return ("≈-" if im_f < 0.0 else "≈") + im_str + "i"
	var sign_str = "+" if im_f > 0.0 else "-"
	return "≈" + re_str + sign_str + im_part

static func _display_decimal(text: String) -> String:
	var p = _parse_number(text)
	if not p.get("ok", false) or p.approx or (p.re_d == 1 and p.im_d == 1):
		return text
	var re := _decimal(p.re_n, p.re_d)
	if p.im_n == 0:
		return ("≈" if re.approx else "") + re.text
	var im := _decimal(p.im_n, p.im_d)
	var im_str: String = {"1": "", "-1": "-"}.get(im.text, im.text) + "i"
	if p.re_n == 0:
		return ("≈" if im.approx else "") + im_str
	var plus := "" if p.im_n < 0 else "+"
	return ("≈" if re.approx or im.approx else "") + re.text + plus + im_str

## n/d written out in full if it ends within 10 places, else 6 significant figures.
static func _decimal(n: int, d: int) -> Dictionary:
	var scale := 1
	for places in range(11):
		if scale % d == 0:
			var out := str(absi(n) / d)
			if places > 0:
				out += "." + str((absi(n) % d) * (scale / d)).lpad(places, "0")
			return {"text": ("-" if n < 0 else "") + out, "approx": false}
		scale *= 10
	return {"text": _format_sig_figs(float(n) / float(d), 6), "approx": true}

static func merge(a: String, op: String, b: String) -> Dictionary:
	return eval_row([a, op, b])

static func split(text: String, op: String) -> Dictionary:
	var num = _parse_number(text)
	if not num.get("ok", false):
		return _fail("that isn't a number I can split")
	if num.approx:
		return _fail("numbers with ≈ can't be split")
	if num.im_n != 0:
		return _fail("numbers with i can't be split")
	var norm_op = "−" if op == "-" else op
	if not norm_op in ["+", "−", "×", "÷", "^", "√"]:
		return _fail(_label(op) + " can't split numbers")
	var n: int = num.re_n
	var shown := _format_value(num)
	var cant: String = shown + " can't be split with " + norm_op
	var too_big: String = "that number is too big to split with " + norm_op

	if norm_op == "÷":
		if num.re_d > 1:
			return _split_ok([str(n), "÷", str(num.re_d)])
		var twice = _safe_mul(n, 2)
		if not twice.ok:
			return _fail(too_big)
		return _split_ok([str(twice.val), "÷", "2"])

	if num.re_d != 1:
		return _fail("only whole numbers can be split with " + norm_op)

	if norm_op == "×":
		if n <= 1:
			return _fail(cant)
		var p = 2 if n % 2 == 0 else -1
		var d = 3
		# ponytail: trial division stops at 1e6 so a huge number can't freeze the game.
		# That settles everything up to 1e12. Use Pollard rho if anyone needs more.
		while p == -1 and d <= 1000000 and d <= n / d:
			if n % d == 0:
				p = d
			d += 2
		if p == -1:
			if d <= n / d:
				return _fail(too_big)
			return _fail(shown + " is prime, it can't be split with ×")
		return _split_ok([str(n / p), "×", str(p)])

	if norm_op == "+":
		if n <= 1:
			return _fail(cant)
		return _split_ok([str(n - 1), "+", "1"])

	if norm_op == "−":
		var up = _safe_add(n, 1)
		if not up.ok:
			return _fail(too_big)
		return _split_ok([str(up.val), "−", "1"])

	if norm_op == "^":
		# Biggest power first, so the base is the smallest one. n < 2^63, so k <= 62.
		for k in range(62, 1, -1):
			var b := _int_root(n, k) if n > 1 else -1
			if b >= 2:
				return _split_ok([str(b), "^", str(k)])
		return _fail(cant)

	if n < 0:
		return _fail("√ can't split numbers below 0")
	var sq = _safe_mul(n, n)
	if not sq.ok:
		return _fail(too_big)
	return {"ok": true, "tokens": ["√", str(sq.val)], "pulled": 1}

static func _split_ok(tokens: Array) -> Dictionary:
	return {"ok": true, "tokens": tokens, "pulled": 2}

## base^k as an int, or -1 if it doesn't fit.
static func _int_pow(base: int, k: int) -> int:
	var out := 1
	for _n in range(k):
		var m = _safe_mul(out, base)
		if not m.ok:
			return -1
		out = m.val
	return out

## The whole number whose kth power is n, or -1 if there isn't one.
static func _int_root(n: int, k: int) -> int:
	if n < 0:
		return -1
	var near := int(round(pow(float(n), 1.0 / k)))
	for b in [near - 1, near, near + 1]:
		if b >= 0 and _int_pow(b, k) == n:
			return b
	return -1

static func _fail(error: String) -> Dictionary:
	return {"ok": false, "error": error}

static func _label(op: String) -> String:
	if op == "abs":
		return "|x|"
	return op.trim_prefix("u")

static func _missing(op: String) -> Dictionary:
	if _is_binary_op(op):
		return _fail(op + " needs a number on both sides")
	return _fail(_label(op) + " needs a number after it")

static func _bad_token(tok: String) -> Dictionary:
	var parts := tok.split("/")
	if parts.size() == 2 and parts[1].is_valid_int() and parts[1].lstrip("+-0").is_empty():
		return _fail("can't divide by 0")
	var short := tok if tok.length() <= 12 else tok.left(12) + "…"
	var bare := tok.lstrip("≈+-−. ")
	if not bare.is_empty() and "0123456789".contains(bare[0]) and bare.replace("/", "").is_valid_float():
		return _fail(TOO_BIG)
	return _fail("I don't know what " + short + " means")

static func eval_row(tokens: Array) -> Dictionary:
	var raw: Array = []
	for t in tokens:
		var s = str(t).strip_edges()
		if not s.is_empty():
			raw.append(s)

	if not raw.is_empty() and raw[-1] == "=":
		raw.pop_back()

	if raw.is_empty():
		return _fail("there's nothing to work out yet")

	for s in raw:
		if s == "=":
			return _fail("= can only go at the end")

	# Normalize ASCII aliases
	for i in range(raw.size()):
		if raw[i] == "*":
			raw[i] = "×"
		elif raw[i] == "/":
			raw[i] = "÷"

	# Insert implicit multiplication. It ranks the same as × and ÷, left to right,
	# so 1 ÷ 2 π is (1 ÷ 2) × π and 6 ÷ 2(1 + 2) is 9.
	var with_mul: Array = []
	for i in range(raw.size()):
		var tok: String = raw[i]
		if with_mul.size() > 0:
			var prev: String = with_mul[-1]
			if _can_precede_mul(prev) and _can_follow_mul(tok):
				if _is_bare_number(tok):
					var left := _bare_left(with_mul)
					if not left.is_empty():
						return _fail("put an operator between %s and %s" % [left, tok])
					# (2) -3 reads as 2 minus 3, so it can't quietly become 2 × −3.
					if tok.begins_with("-") or tok.begins_with("−"):
						return _fail("put an operator before " + tok)
				with_mul.append("×")
		with_mul.append(tok)

	# Check the order of things and mark unary minus / plus. After this pass
	# every operator is sure to have its numbers.
	var stream: Array = []
	var want_number := true
	for tok: String in with_mul:
		var sym: String = "−" if tok == "-" else tok
		if want_number:
			if sym == "−" or sym == "+":
				stream.append("u" + sym)
				continue
			if sym == ")" and not stream.is_empty():
				if stream[-1] == "(":
					return _fail("( ) needs a number inside")
				return _missing(stream[-1])
			if _is_binary_op(sym):
				return _missing(sym)
			if sym == "!" or sym == "%":
				return _fail(sym + " needs a number before it")
			if sym == ")":
				return _fail("a ) is missing its (")
			want_number = sym == "(" or _is_prefix_op(sym)
		elif _is_binary_op(sym):
			want_number = true
		elif not sym in ["!", "%", ")"]:
			return _bad_token(sym)
		stream.append(sym)

	if want_number:
		if stream[-1] == "(":
			return _fail("a ( is missing its )")
		return _missing(stream[-1])

	# Shunting-yard evaluation
	var values: Array = []
	var ops: Array = []

	for tok in stream:
		if tok == "!":
			var v = values.pop_back()
			var res = _eval_factorial(v)
			if not res.ok: return res
			values.push_back(res.val)
		elif tok == "%":
			var v = values.pop_back()
			var res = _eval_percent(v)
			if not res.ok: return res
			values.push_back(res.val)
		elif tok == "(":
			ops.push_back("(")
		elif tok == ")":
			while not ops.is_empty() and ops[-1] != "(":
				var op: String = ops.pop_back()
				var res = _eval_op(op, values)
				if not res.ok: return res
			if ops.is_empty():
				return _fail("a ) is missing its (")
			ops.pop_back()
			# sin(x)^2 means (sin x)^2, so a function grabs its brackets right away.
			if not ops.is_empty() and ops[-1] in FUNCTIONS:
				var res = _eval_op(ops.pop_back(), values)
				if not res.ok: return res
		elif _is_prefix_op(tok):
			# Nothing before a prefix op can be finished yet (2 ^ −2).
			ops.push_back(tok)
		elif _is_binary_op(tok):
			var prec = _op_prec(tok)
			var assoc = _op_assoc(tok)
			while not ops.is_empty() and ops[-1] != "(":
				var top_op: String = ops[-1]
				var top_prec = _op_prec(top_op)
				if (assoc == 0 and prec <= top_prec) or (assoc == 1 and prec < top_prec):
					ops.pop_back()
					var res = _eval_op(top_op, values)
					if not res.ok: return res
				else:
					break
			ops.push_back(tok)
		else:
			var parsed = _parse_number(tok)
			if not parsed.get("ok", false):
				return _bad_token(tok)
			values.push_back(parsed)

	while not ops.is_empty():
		var op: String = ops.pop_back()
		if op == "(":
			return _fail("a ( is missing its )")
		var res = _eval_op(op, values)
		if not res.ok: return res

	return {"ok": true, "text": _format_value(values[0])}

# --- Shunting-yard helpers ---

static func _can_precede_mul(tok: String) -> bool:
	return tok == ")" or tok == "!" or tok == "%" or is_number(tok)

static func _can_follow_mul(tok: String) -> bool:
	return tok == "(" or tok in FUNCTIONS or is_number(tok)

static func _is_bare_number(tok: String) -> bool:
	return is_number(tok) and not (tok == "i" or tok in CONSTANT_NAMES.values())

## The operand ending `before` if it's a plain number (with any ! or % on it).
## "" if it's a constant, a bracket group or a function call: those may multiply
## the next number without a ×.
static func _bare_left(before: Array) -> String:
	var at := before.size() - 1
	var suffix := ""
	while at >= 0 and before[at] in ["!", "%"]:
		suffix = before[at] + suffix
		at -= 1
	if at < 0 or not _is_bare_number(before[at]):
		return ""
	var head := at - 1
	while head >= 0 and before[head] in ["-", "−", "+"]:
		head -= 1
	if head >= 0 and before[head] in FUNCTIONS:
		return ""
	return before[at] + suffix

static func _is_binary_op(tok: String) -> bool:
	return tok in ["+", "−", "×", "÷", "^"]

static func _is_prefix_op(tok: String) -> bool:
	return tok == "u−" or tok == "u+" or tok in FUNCTIONS

static func _op_prec(op: String) -> int:
	if op == "+" or op == "−":
		return 1
	elif op == "×" or op == "÷":
		return 2
	elif _is_prefix_op(op):
		return 3
	elif op == "^":
		return 4
	return 0

static func _op_assoc(op: String) -> int:
	# 0 = LEFT, 1 = RIGHT
	if _is_prefix_op(op) or op == "^":
		return 1
	return 0

static func _eval_op(op: String, values: Array) -> Dictionary:
	var res: Dictionary
	if _is_prefix_op(op):
		res = _eval_unary(op, values.pop_back(), values)
	else:
		var b = values.pop_back()
		var a = values.pop_back()
		res = _eval_binary(op, a, b)
		if res.ok:
			values.push_back(res.val)
	if not res.ok:
		return res
	# Stop inf and nan here, before a later step can turn them into a fake answer.
	var top: Dictionary = values[-1]
	if top.approx and not (_in_range(top.re) and _in_range(top.im)):
		return _fail(TOO_BIG)
	return {"ok": true}

static func _in_range(f: float) -> bool:
	return is_finite(f) and absf(f) <= FLOAT_LIMIT

static func _eval_unary(op: String, val: Dictionary, values: Array) -> Dictionary:
	if op == "u+":
		values.push_back(val)
		return {"ok": true}
	elif op == "u−":
		var neg_val = _negate(val)
		values.push_back(neg_val)
		return {"ok": true}
	elif op == "√":
		var res = _eval_sqrt(val)
		if not res.ok: return res
		values.push_back(res.val)
		return {"ok": true}
	elif op == "abs":
		var res = _eval_abs(val)
		if not res.ok: return res
		values.push_back(res.val)
		return {"ok": true}
	elif op == "sin":
		var res = _eval_sin(val)
		if not res.ok: return res
		values.push_back(res.val)
		return {"ok": true}
	elif op == "cos":
		var res = _eval_cos(val)
		if not res.ok: return res
		values.push_back(res.val)
		return {"ok": true}
	elif op == "tan":
		var res = _eval_tan(val)
		if not res.ok: return res
		values.push_back(res.val)
		return {"ok": true}
	elif op == "log":
		var res = _eval_log(val)
		if not res.ok: return res
		values.push_back(res.val)
		return {"ok": true}
	elif op == "ln":
		var res = _eval_ln(val)
		if not res.ok: return res
		values.push_back(res.val)
		return {"ok": true}
	return _bad_token(op)

static func _eval_binary(op: String, a: Dictionary, b: Dictionary) -> Dictionary:
	if op == "+":
		return _add(a, b)
	elif op == "−":
		return _sub(a, b)
	elif op == "×":
		return _mul(a, b)
	elif op == "÷":
		return _div(a, b)
	elif op == "^":
		return _pow(a, b)
	return _bad_token(op)

# --- Value creation and reduction ---

static func _gcd(a: int, b: int) -> int:
	a = abs(a)
	b = abs(b)
	while b != 0:
		var t = b
		b = a % b
		a = t
	return a

static func _is_sq(n: int) -> bool:
	if n < 0: return false
	if n == 0 or n == 1: return true
	var r = int(round(sqrt(float(n))))
	return r * r == n

static func _isqrt(n: int) -> int:
	return int(round(sqrt(float(n))))

static func _make_exact(re_n: int, re_d: int = 1, im_n: int = 0, im_d: int = 1) -> Dictionary:
	if re_d < 0:
		re_n = -re_n
		re_d = -re_d
	if im_d < 0:
		im_n = -im_n
		im_d = -im_d
	if re_n == 0:
		re_d = 1
	else:
		var g = _gcd(re_n, re_d)
		re_n /= g
		re_d /= g
	if im_n == 0:
		im_d = 1
	else:
		var g = _gcd(im_n, im_d)
		im_n /= g
		im_d /= g
	return {"ok": true, "approx": false, "re_n": re_n, "re_d": re_d, "im_n": im_n, "im_d": im_d}

static func _make_approx(re: float, im: float = 0.0, overflow: bool = false) -> Dictionary:
	# + 0.0 turns −0.0 into 0.0, which also keeps ln on the right side of its cut.
	var val = {"ok": true, "approx": true, "re": re + 0.0, "im": im + 0.0, "overflow": overflow}
	return _apply_snap(val)

## A float that lands on a simple fraction (up to twelfths) becomes exact: sin(π/6) is 1/2.
static func _apply_snap(val: Dictionary) -> Dictionary:
	if not val.approx or val.get("overflow", false):
		return val
	var re := _snap_part(val.re)
	var im := _snap_part(val.im)
	if re.ok and im.ok:
		return _make_exact(re.n, re.d, im.n, im.d)
	return val

## Only float noise is forgiven, and a tiny number never becomes 0.
## ponytail: stops at 1e6, past that √(n² + 1) is too close to n to tell apart.
static func _snap_part(f: float) -> Dictionary:
	if f == 0.0:
		return {"ok": true, "n": 0, "d": 1}
	if absf(f) <= 1e6:
		for d in range(1, 13):
			var n := roundf(f * d)
			if n != 0.0 and absf(f - n / d) <= 4e-15 * maxf(1.0, absf(f)):
				return {"ok": true, "n": int(n), "d": d}
	return {"ok": false}

## 0 if v is only rounding noise left over from parts of size `scale`.
## π − π leftovers go, a real small number like e^−30 stays.
static func _cancel(v: float, scale: float) -> float:
	return 0.0 if absf(v) <= minf(4e-15 * scale, 1e-12) else v

## sin or cos of `angle` that should be 0 comes out as 0 (sin π).
static func _wave(v: float, angle: float) -> float:
	return _cancel(v, absf(angle)) if absf(angle) >= 1.0 else v

# --- Safe integer arithmetic ---

static func _safe_add(a: int, b: int) -> Dictionary:
	if b > 0 and a > INT64_MAX - b: return {"ok": false}
	if b < 0 and a < INT64_MIN - b: return {"ok": false}
	return _checked(a + b)

static func _safe_sub(a: int, b: int) -> Dictionary:
	if b < 0 and a > INT64_MAX + b: return {"ok": false}
	if b > 0 and a < INT64_MIN + b: return {"ok": false}
	return _checked(a - b)

static func _safe_mul(a: int, b: int) -> Dictionary:
	if a == 0 or b == 0: return {"ok": true, "val": 0}
	if a > 0:
		if b > 0:
			if a > INT64_MAX / b: return {"ok": false}
		else:
			if b < INT64_MIN / a: return {"ok": false}
	else:
		if b > 0:
			if a < INT64_MIN / b: return {"ok": false}
		else:
			if a < INT64_MAX / b: return {"ok": false}
	return _checked(a * b)

## INT64_MIN counts as overflow: it can't be negated, and INT64_MIN / -1 crashes.
static func _checked(v: int) -> Dictionary:
	return {"ok": v != INT64_MIN, "val": v}

# --- Rational arithmetic ---

static func _rat_add(a_n: int, a_d: int, b_n: int, b_d: int) -> Dictionary:
	var g = _gcd(a_d, b_d)
	var ad_prime: int = a_d / g
	var bd_prime: int = b_d / g
	var m1 = _safe_mul(a_n, bd_prime)
	var m2 = _safe_mul(b_n, ad_prime)
	if not m1.ok or not m2.ok: return {"ok": false}
	var sum = _safe_add(m1.val, m2.val)
	if not sum.ok: return {"ok": false}
	var den1 = _safe_mul(ad_prime, b_d)
	if not den1.ok: return {"ok": false}
	return {"ok": true, "n": sum.val, "d": den1.val}

static func _rat_sub(a_n: int, a_d: int, b_n: int, b_d: int) -> Dictionary:
	return _rat_add(a_n, a_d, -b_n, b_d)

static func _rat_mul(a_n: int, a_d: int, b_n: int, b_d: int) -> Dictionary:
	var g1 = _gcd(abs(a_n), b_d)
	var g2 = _gcd(abs(b_n), a_d)
	var an_p: int = a_n / g1
	var bd_p: int = b_d / g1
	var bn_p: int = b_n / g2
	var ad_p: int = a_d / g2
	var num = _safe_mul(an_p, bn_p)
	var den = _safe_mul(ad_p, bd_p)
	if not num.ok or not den.ok: return {"ok": false}
	return {"ok": true, "n": num.val, "d": den.val}

static func _rat_div(a_n: int, a_d: int, b_n: int, b_d: int) -> Dictionary:
	if b_n == 0:
		return {"ok": false, "div_zero": true}
	return _rat_mul(a_n, a_d, b_d, b_n)

# --- Arithmetic operations ---

static func _negate(a: Dictionary) -> Dictionary:
	if not a.approx:
		return _make_exact(-a.re_n, a.re_d, -a.im_n, a.im_d)
	return _make_approx(-a.re, -a.im, a.get("overflow", false))

static func _to_float_re(v: Dictionary) -> float:
	return v.re if v.approx else (float(v.re_n) / float(v.re_d))

static func _to_float_im(v: Dictionary) -> float:
	return v.im if v.approx else (float(v.im_n) / float(v.im_d))

static func _add(a: Dictionary, b: Dictionary) -> Dictionary:
	if not a.approx and not b.approx:
		var r = _rat_add(a.re_n, a.re_d, b.re_n, b.re_d)
		var i = _rat_add(a.im_n, a.im_d, b.im_n, b.im_d)
		if r.ok and i.ok:
			return {"ok": true, "val": _make_exact(r.n, r.d, i.n, i.d)}
	# Float fallback
	var re = _cancel(_to_float_re(a) + _to_float_re(b), maxf(absf(_to_float_re(a)), absf(_to_float_re(b))))
	var im = _cancel(_to_float_im(a) + _to_float_im(b), maxf(absf(_to_float_im(a)), absf(_to_float_im(b))))
	var ovf: bool = a.get("overflow", false) or b.get("overflow", false) or (not a.approx and not b.approx)
	return {"ok": true, "val": _make_approx(re, im, ovf)}

static func _sub(a: Dictionary, b: Dictionary) -> Dictionary:
	if not a.approx and not b.approx:
		var r = _rat_sub(a.re_n, a.re_d, b.re_n, b.re_d)
		var i = _rat_sub(a.im_n, a.im_d, b.im_n, b.im_d)
		if r.ok and i.ok:
			return {"ok": true, "val": _make_exact(r.n, r.d, i.n, i.d)}
	var re = _cancel(_to_float_re(a) - _to_float_re(b), maxf(absf(_to_float_re(a)), absf(_to_float_re(b))))
	var im = _cancel(_to_float_im(a) - _to_float_im(b), maxf(absf(_to_float_im(a)), absf(_to_float_im(b))))
	var ovf: bool = a.get("overflow", false) or b.get("overflow", false) or (not a.approx and not b.approx)
	return {"ok": true, "val": _make_approx(re, im, ovf)}

static func _mul(a: Dictionary, b: Dictionary) -> Dictionary:
	if not a.approx and not b.approx:
		if a.im_n == 0 and b.im_n == 0:
			var r = _rat_mul(a.re_n, a.re_d, b.re_n, b.re_d)
			if r.ok:
				return {"ok": true, "val": _make_exact(r.n, r.d, 0, 1)}
		else:
			var ac = _rat_mul(a.re_n, a.re_d, b.re_n, b.re_d)
			var bd = _rat_mul(a.im_n, a.im_d, b.im_n, b.im_d)
			var ad = _rat_mul(a.re_n, a.re_d, b.im_n, b.im_d)
			var bc = _rat_mul(a.im_n, a.im_d, b.re_n, b.re_d)
			if ac.ok and bd.ok and ad.ok and bc.ok:
				var r = _rat_sub(ac.n, ac.d, bd.n, bd.d)
				var i = _rat_add(ad.n, ad.d, bc.n, bc.d)
				if r.ok and i.ok:
					return {"ok": true, "val": _make_exact(r.n, r.d, i.n, i.d)}
	var a_re = _to_float_re(a)
	var a_im = _to_float_im(a)
	var b_re = _to_float_re(b)
	var b_im = _to_float_im(b)
	var re = _cancel(a_re * b_re - a_im * b_im, absf(a_re * b_re) + absf(a_im * b_im))
	var im = _cancel(a_re * b_im + a_im * b_re, absf(a_re * b_im) + absf(a_im * b_re))
	# Two numbers that aren't 0 never multiply to 0.
	if re == 0.0 and im == 0.0 and (a_re != 0.0 or a_im != 0.0) and (b_re != 0.0 or b_im != 0.0):
		return _fail(TOO_SMALL)
	var ovf: bool = a.get("overflow", false) or b.get("overflow", false) or (not a.approx and not b.approx)
	return {"ok": true, "val": _make_approx(re, im, ovf)}

static func _div(a: Dictionary, b: Dictionary) -> Dictionary:
	if not b.approx and b.re_n == 0 and b.im_n == 0:
		return {"ok": false, "error": "can't divide by 0"}
	if b.approx and b.re == 0.0 and b.im == 0.0:
		return {"ok": false, "error": "can't divide by 0"}

	if not a.approx and not b.approx:
		if a.im_n == 0 and b.im_n == 0:
			var r = _rat_div(a.re_n, a.re_d, b.re_n, b.re_d)
			if r.get("div_zero", false):
				return {"ok": false, "error": "can't divide by 0"}
			if r.ok:
				return {"ok": true, "val": _make_exact(r.n, r.d, 0, 1)}
		else:
			# (a + bi)/(c + di) = (ac + bd)/(c^2 + d^2) + (bc - ad)/(c^2 + d^2) i
			var c2 = _rat_mul(b.re_n, b.re_d, b.re_n, b.re_d)
			var d2 = _rat_mul(b.im_n, b.im_d, b.im_n, b.im_d)
			if c2.ok and d2.ok:
				var denom = _rat_add(c2.n, c2.d, d2.n, d2.d)
				var ac = _rat_mul(a.re_n, a.re_d, b.re_n, b.re_d)
				var bd = _rat_mul(a.im_n, a.im_d, b.im_n, b.im_d)
				var bc = _rat_mul(a.im_n, a.im_d, b.re_n, b.re_d)
				var ad = _rat_mul(a.re_n, a.re_d, b.im_n, b.im_d)
				if denom.ok and ac.ok and bd.ok and bc.ok and ad.ok:
					var num_re = _rat_add(ac.n, ac.d, bd.n, bd.d)
					var num_im = _rat_sub(bc.n, bc.d, ad.n, ad.d)
					if num_re.ok and num_im.ok:
						var r = _rat_div(num_re.n, num_re.d, denom.n, denom.d)
						var i = _rat_div(num_im.n, num_im.d, denom.n, denom.d)
						if r.ok and i.ok:
							return {"ok": true, "val": _make_exact(r.n, r.d, i.n, i.d)}
	var a_re = _to_float_re(a)
	var a_im = _to_float_im(a)
	var b_re = _to_float_re(b)
	var b_im = _to_float_im(b)
	var re: float
	var im: float
	if a_im == 0.0 and b_im == 0.0:
		# Plain division: b² would overflow or vanish for very big or small b.
		re = a_re / b_re
		im = 0.0
	else:
		var denom = b_re * b_re + b_im * b_im
		if denom == 0.0:
			return _fail("can't divide by 0")
		re = _cancel(a_re * b_re + a_im * b_im, absf(a_re * b_re) + absf(a_im * b_im)) / denom
		im = _cancel(a_im * b_re - a_re * b_im, absf(a_im * b_re) + absf(a_re * b_im)) / denom
	if re == 0.0 and im == 0.0 and (a_re != 0.0 or a_im != 0.0):
		return _fail(TOO_SMALL)
	var ovf: bool = a.get("overflow", false) or b.get("overflow", false) or (not a.approx and not b.approx)
	return {"ok": true, "val": _make_approx(re, im, ovf)}

## 0^0 is 1. A fraction power of a negative number takes the principal complex
## root, so (−8)^(1/3) is 1 + √3 i, and ^(1/2) always matches √.
static func _pow(a: Dictionary, b: Dictionary) -> Dictionary:
	if not b.approx and b.im_n == 0 and b.re_d > 1:
		var root := {}
		if b.re_d == 2:
			root = _eval_sqrt(a).val
		elif b.re_d <= 62 and not a.approx and a.im_n == 0:
			var top := _int_root(a.re_n, b.re_d)
			var bottom := _int_root(a.re_d, b.re_d)
			if top >= 0 and bottom >= 0:
				root = _make_exact(top, bottom)
		if not root.is_empty():
			if b.re_n == 1:
				return {"ok": true, "val": root}
			return _pow(root, _make_exact(b.re_n))
	var exact_int: bool = not a.approx and not b.approx and b.im_n == 0 and b.re_d == 1
	if exact_int:
		var k: int = b.re_n
		if k < 0 and a.re_n == 0 and a.im_n == 0:
			return _fail("can't divide by 0")
		# Square and multiply. Stops as soon as the numbers stop fitting.
		var cur: Dictionary = a
		var res: Dictionary = _make_exact(1)
		var p: int = absi(k)
		while p > 0 and not res.approx and not cur.approx:
			if p % 2 == 1:
				res = _mul(res, cur).val
			p /= 2
			if p > 0:
				cur = _mul(cur, cur).val
		if p == 0 and not res.approx:
			if k < 0:
				return _div(_make_exact(1), res)
			return {"ok": true, "val": res}

	var a_re = _to_float_re(a)
	var a_im = _to_float_im(a)
	var b_re = _to_float_re(b)
	var b_im = _to_float_im(b)
	# An exact whole power that didn't fit must stay ≈, never snap back.
	var ovf: bool = a.get("overflow", false) or b.get("overflow", false) or (exact_int and not a.approx)
	if a_re == 0.0 and a_im == 0.0:
		if b_re > 0.0:
			return {"ok": true, "val": _make_exact(0)}
		if b_re == 0.0 and b_im == 0.0:
			return {"ok": true, "val": _make_exact(1)}
		if b_im == 0.0:
			return _fail("can't divide by 0")
		return _fail("0 to that power has no answer")
	# Real answer: pow() has no leftover imaginary dust, unlike exp(b ln a).
	if a_im == 0.0 and b_im == 0.0 and (a_re > 0.0 or b_re == round(b_re)):
		var power := pow(a_re, b_re)
		if power == 0.0:
			return _fail(TOO_SMALL)
		return {"ok": true, "val": _make_approx(power, 0.0, ovf)}
	# Float complex power: A^B = exp(B * ln(A))
	var r = sqrt(a_re * a_re + a_im * a_im)
	var theta = atan2(a_im, a_re)
	var ln_r = log(r)
	var u = b_re * ln_r - b_im * theta
	var v = b_im * ln_r + b_re * theta
	var mag = exp(u)
	if mag == 0.0:
		return _fail(TOO_SMALL)
	return {"ok": true, "val": _make_approx(mag * _wave(cos(v), v), mag * _wave(sin(v), v), ovf)}

static func _eval_sqrt(val: Dictionary) -> Dictionary:
	if not val.approx and val.im_n == 0:
		if val.re_n >= 0:
			if _is_sq(val.re_n) and _is_sq(val.re_d):
				return {"ok": true, "val": _make_exact(_isqrt(val.re_n), _isqrt(val.re_d), 0, 1)}
			else:
				return {"ok": true, "val": _make_approx(sqrt(float(val.re_n) / float(val.re_d)), 0.0)}
		else:
			var pos = -val.re_n
			if _is_sq(pos) and _is_sq(val.re_d):
				return {"ok": true, "val": _make_exact(0, 1, _isqrt(pos), _isqrt(val.re_d))}
			else:
				return {"ok": true, "val": _make_approx(0.0, sqrt(float(pos) / float(val.re_d)))}
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if b == 0.0:
		var root := sqrt(absf(a))
		return {"ok": true, "val": _make_approx(root, 0.0) if a >= 0.0 else _make_approx(0.0, root)}
	var r = _magnitude(a, b)
	var theta = atan2(b, a)
	var s = sqrt(r)
	return {"ok": true, "val": _make_approx(s * cos(theta / 2.0), s * sin(theta / 2.0))}

static func _eval_abs(val: Dictionary) -> Dictionary:
	if not val.approx and val.im_n == 0:
		return {"ok": true, "val": _make_exact(abs(val.re_n), val.re_d, 0, 1)}
	if not val.approx:
		# |a + bi| = √(a² + b²), exact when the squares fit.
		var a2 := _rat_mul(val.re_n, val.re_d, val.re_n, val.re_d)
		var b2 := _rat_mul(val.im_n, val.im_d, val.im_n, val.im_d)
		if a2.ok and b2.ok:
			var sum := _rat_add(a2.n, a2.d, b2.n, b2.d)
			if sum.ok:
				return _eval_sqrt(_make_exact(sum.n, sum.d))
	return {"ok": true, "val": _make_approx(_magnitude(_to_float_re(val), _to_float_im(val)), 0.0)}

## sqrt(a² + b²) without overflowing on the way.
static func _magnitude(a: float, b: float) -> float:
	var big := maxf(absf(a), absf(b))
	if big == 0.0:
		return 0.0
	return big * sqrt(pow(a / big, 2.0) + pow(b / big, 2.0))

static func _eval_sin(val: Dictionary) -> Dictionary:
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if b == 0.0:
		return {"ok": true, "val": _make_approx(_wave(sin(a), a), 0.0)}
	var re = _wave(sin(a), a) * ((exp(b) + exp(-b)) / 2.0)
	var im = _wave(cos(a), a) * ((exp(b) - exp(-b)) / 2.0)
	return {"ok": true, "val": _make_approx(re, im)}

static func _eval_cos(val: Dictionary) -> Dictionary:
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if b == 0.0:
		return {"ok": true, "val": _make_approx(_wave(cos(a), a), 0.0)}
	var re = _wave(cos(a), a) * ((exp(b) + exp(-b)) / 2.0)
	var im = -_wave(sin(a), a) * ((exp(b) - exp(-b)) / 2.0)
	return {"ok": true, "val": _make_approx(re, im)}

static func _eval_tan(val: Dictionary) -> Dictionary:
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if b == 0.0:
		if _wave(cos(a), a) == 0.0:
			return _fail("tan has no answer there")
		return {"ok": true, "val": _make_approx(0.0 if _wave(sin(a), a) == 0.0 else tan(a), 0.0)}
	var s_re = _wave(sin(a), a) * ((exp(b) + exp(-b)) / 2.0)
	var s_im = _wave(cos(a), a) * ((exp(b) - exp(-b)) / 2.0)
	var c_re = _wave(cos(a), a) * ((exp(b) + exp(-b)) / 2.0)
	var c_im = -_wave(sin(a), a) * ((exp(b) - exp(-b)) / 2.0)
	var denom = c_re * c_re + c_im * c_im
	if denom == 0.0:
		return _fail("tan has no answer there")
	return {"ok": true, "val": _make_approx((s_re * c_re + s_im * c_im) / denom, (s_im * c_re - s_re * c_im) / denom)}

static func _eval_log(val: Dictionary) -> Dictionary:
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if a == 0.0 and b == 0.0:
		return _fail("log of 0 has no answer")
	var r = _magnitude(a, b)
	var theta = atan2(b, a)
	var ln10 = log(10.0)
	return {"ok": true, "val": _make_approx(log(r) / ln10, theta / ln10)}

static func _eval_ln(val: Dictionary) -> Dictionary:
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if a == 0.0 and b == 0.0:
		return _fail("ln of 0 has no answer")
	var r = _magnitude(a, b)
	var theta = atan2(b, a)
	return {"ok": true, "val": _make_approx(log(r), theta)}

static func _eval_percent(val: Dictionary) -> Dictionary:
	if not val.approx:
		var r = _rat_div(val.re_n, val.re_d, 100, 1)
		var i = _rat_div(val.im_n, val.im_d, 100, 1)
		if r.ok and i.ok:
			return {"ok": true, "val": _make_exact(r.n, r.d, i.n, i.d)}
	var ovf: bool = val.get("overflow", false) or not val.approx
	return {"ok": true, "val": _make_approx(_to_float_re(val) / 100.0, _to_float_im(val) / 100.0, ovf)}

static func _eval_factorial(val: Dictionary) -> Dictionary:
	if val.approx or val.im_n != 0 or val.re_d != 1 or val.re_n < 0:
		return _fail("! only works on whole numbers like 0, 1, 2")
	if val.re_n > 20:
		return _fail("! only works up to 20")
	var f = 1
	for i in range(2, val.re_n + 1):
		f *= i
	return {"ok": true, "val": _make_exact(f, 1, 0, 1)}

# --- Parsing and Formatting ---

## One real part: whole, fraction or decimal. Exact when it fits in 64 bits.
static func _parse_component(c: String) -> Dictionary:
	c = c.strip_edges()
	if c.contains("/"):
		var parts = c.split("/")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			return {"ok": false}
		if parts[1].lstrip("+-0").is_empty():
			return {"ok": false}
		if _fits_int(parts[0]) and _fits_int(parts[1]):
			return {"ok": true, "approx": false, "n": _to_int(parts[0]), "d": _to_int(parts[1])}
		return _float_component(_safe_float(parts[0]) / _safe_float(parts[1]))
	if c.is_valid_int():
		if _fits_int(c):
			return {"ok": true, "approx": false, "n": _to_int(c), "d": 1}
		return _float_component(_safe_float(c))
	if not c.is_valid_float():
		return {"ok": false}
	# A finite decimal is a fraction: 1.5 is 15/10.
	var dot := c.find(".")
	if dot >= 0 and c.findn("e") < 0:
		var frac := c.substr(dot + 1).rstrip("0")
		var digits := c.left(dot) + frac
		if digits in ["", "+", "-"]:
			digits = "0"
		if frac.length() <= 18 and _fits_int(digits):
			return {"ok": true, "approx": false, "n": _to_int(digits), "d": _int_pow(10, frac.length())}
	return _float_component(_safe_float(c))

static func _float_component(f: float) -> Dictionary:
	return {"ok": _in_range(f), "approx": true, "f": f}

## Digits without sign and leading zeros. int() logs an engine error past 64 bits.
static func _fits_int(s: String) -> bool:
	var digits := s.lstrip("+-").lstrip("0")
	return digits.length() < 19 or (digits.length() == 19 and digits <= str(INT64_MAX))

static func _to_int(s: String) -> int:
	var v := s.lstrip("+-").lstrip("0").to_int()
	return -v if s.begins_with("-") else v

## float() that returns INF for out of range text. Godot warns "Exponent too high"
## on very long digit strings or exponents, so those never reach it.
static func _safe_float(s: String) -> float:
	var e_at := s.findn("e")
	var mantissa := s if e_at < 0 else s.left(e_at)
	var exponent := "0" if e_at < 0 else s.substr(e_at + 1)
	if not exponent.is_valid_int() or exponent.length() > 5:
		return INF
	var minus := "-" if mantissa.begins_with("-") else ""
	mantissa = mantissa.lstrip("+-").lstrip("0")
	var dot := mantissa.find(".")
	var whole := mantissa if dot < 0 else mantissa.left(dot)
	var frac := "" if dot < 0 else mantissa.substr(dot + 1, 40)
	if whole.length() + absi(exponent.to_int()) > 400:
		return INF
	if whole.is_empty():
		whole = "0"
	return (minus + whole + "." + frac + "0e" + exponent).to_float()

static func _parse_number(s: String) -> Dictionary:
	s = s.strip_edges()
	s = s.replace("−", "-")
	var is_approx = false
	if s.begins_with("≈"):
		is_approx = true
		s = s.substr(1).strip_edges()
	if s == "π":
		return _make_approx(PI, 0.0)
	if s == "τ":
		return _make_approx(TAU, 0.0)
	if s == "φ":
		return _make_approx((1.0 + sqrt(5.0)) / 2.0, 0.0)
	if s == "e":
		return _make_approx(exp(1.0), 0.0)

	if s.ends_with("i"):
		var without_i = s.substr(0, s.length() - 1)
		var sep_idx = -1
		for idx in range(without_i.length() - 1, 0, -1):
			var ch = without_i[idx]
			if ch == "+" or ch == "-":
				var prev = without_i[idx - 1]
				if prev != "e" and prev != "E":
					sep_idx = idx
					break
		var re_str = "0"
		var im_str = without_i
		if sep_idx > 0:
			re_str = without_i.substr(0, sep_idx)
			im_str = without_i.substr(sep_idx)
			if im_str == "+": im_str = "1"
			elif im_str == "-": im_str = "-1"
			elif im_str.begins_with("+"): im_str = im_str.substr(1)
		else:
			if im_str == "": im_str = "1"
			elif im_str == "-": im_str = "-1"
			elif im_str == "+": im_str = "1"

		var re_c = _parse_component(re_str)
		var im_c = _parse_component(im_str)
		if not re_c.ok or not im_c.ok:
			return {"ok": false}
		if is_approx or re_c.approx or im_c.approx:
			var re_f: float = re_c.f if re_c.approx else (float(re_c.n) / float(re_c.d))
			var im_f: float = im_c.f if im_c.approx else (float(im_c.n) / float(im_c.d))
			return {"ok": true, "approx": true, "re": re_f, "im": im_f}
		else:
			return _make_exact(re_c.n, re_c.d, im_c.n, im_c.d)
	else:
		var c = _parse_component(s)
		if not c.ok:
			return {"ok": false}
		if is_approx or c.approx:
			var f: float = c.f if c.approx else (float(c.n) / float(c.d))
			return {"ok": true, "approx": true, "re": f, "im": 0.0}
		else:
			return _make_exact(c.n, c.d, 0, 1)

static func _format_rational(n: int, d: int) -> String:
	if d == 1:
		return str(n)
	return str(n) + "/" + str(d)

static func _format_value(val: Dictionary) -> String:
	if val.approx:
		var snapped = _apply_snap(val)
		if not snapped.approx:
			val = snapped

	if not val.approx:
		var re_n: int = val.re_n
		var re_d: int = val.re_d
		var im_n: int = val.im_n
		var im_d: int = val.im_d
		if im_n == 0:
			return _format_rational(re_n, re_d)
		if re_n == 0:
			if im_n == 1 and im_d == 1: return "i"
			if im_n == -1 and im_d == 1: return "-i"
			return _format_rational(im_n, im_d) + "i"
		var r_str = _format_rational(re_n, re_d)
		var i_str = ""
		if im_n == 1 and im_d == 1:
			i_str = "+i"
		elif im_n == -1 and im_d == 1:
			i_str = "-i"
		elif im_n > 0:
			i_str = "+" + _format_rational(im_n, im_d) + "i"
		else:
			i_str = _format_rational(im_n, im_d) + "i"
		return r_str + i_str
	else:
		var re_str := _float_text(val.re)
		var im_s := _float_text(val.im)
		if val.im == 0.0:
			return "≈" + re_str
		if val.re == 0.0:
			if val.im == 1.0: return "≈i"
			if val.im == -1.0: return "≈-i"
			return "≈" + im_s + "i"
		if val.im > 0.0:
			var part = "+i" if val.im == 1.0 else ("+" + im_s + "i")
			return "≈" + re_str + part
		else:
			var part = "-i" if val.im == -1.0 else (im_s + "i")
			return "≈" + re_str + part

## Every digit, so a stored ≈ number reads back unchanged. str() drops the last few.
static func _float_text(f: float) -> String:
	if f == roundf(f) and absf(f) < 1e15:
		return str(f)
	return String.num_scientific(f)

static func _format_sig_figs(f: float, sig: int = 6) -> String:
	if f == 0.0:
		return "0"
	var sign_str = "-" if f < 0.0 else ""
	f = abs(f)
	var exponent = int(floor(log(f) / log(10.0)))
	if exponent >= 6 or exponent <= -5:
		var scaled = f / pow(10.0, exponent)
		var factor = pow(10.0, sig - 1)
		scaled = round(scaled * factor) / factor
		if scaled >= 10.0:
			scaled /= 10.0
			exponent += 1
		var dec_places = sig - 1
		var s = "%.*f" % [dec_places, scaled]
		while s.ends_with("0"):
			s = s.substr(0, s.length() - 1)
		if s.ends_with("."):
			s = s.substr(0, s.length() - 1)
		var exp_sign = "+" if exponent >= 0 else "-"
		var exp_val = abs(exponent)
		var exp_str = "e%s%02d" % [exp_sign, exp_val]
		return sign_str + s + exp_str
	else:
		var dec_places = max(0, sig - 1 - exponent)
		var factor = pow(10.0, dec_places)
		var rounded = round(f * factor) / factor
		var s = "%.*f" % [dec_places, rounded]
		if s.contains("."):
			while s.ends_with("0"):
				s = s.substr(0, s.length() - 1)
			if s.ends_with("."):
				s = s.substr(0, s.length() - 1)
		return sign_str + s
