class_name Maths
extends RefCounted

## Math engine for One Up. Pure static logic: exact rationals and complex numbers,
## float fallback with "≈", shunting-yard row evaluator, split, merge, and age groups.

const INT64_MAX: int = 9223372036854775807
const INT64_MIN: int = -9223372036854775807 - 1

const OPERATORS: Array = [
	{"id": "+", "label": "+", "group": "tiny"},
	{"id": "−", "label": "−", "group": "tiny"},
	{"id": "=", "label": "=", "group": "tiny"},
	{"id": "×", "label": "×", "group": "small"},
	{"id": "÷", "label": "÷", "group": "middle"},
	{"id": "(", "label": "(", "group": "middle"},
	{"id": ")", "label": ")", "group": "middle"},
	{"id": "^", "label": "^", "group": "big"},
	{"id": "√", "label": "√", "group": "big"},
	{"id": "%", "label": "%", "group": "big"},
	{"id": "π", "label": "π", "group": "big"},
	{"id": "i", "label": "i", "group": "huge"},
	{"id": "e", "label": "e", "group": "huge"},
	{"id": "!", "label": "!", "group": "huge"},
	{"id": "abs", "label": "|x|", "group": "huge"},
	{"id": "sin", "label": "sin", "group": "huge"},
	{"id": "cos", "label": "cos", "group": "huge"},
	{"id": "tan", "label": "tan", "group": "huge"},
	{"id": "log", "label": "log", "group": "huge"},
	{"id": "ln", "label": "ln", "group": "huge"}
]

const GROUPS: Array = [
	{
		"id": "tiny",
		"name": "Tiny",
		"min_age": 3,
		"max_age": 5,
		"ops": ["+", "−", "="],
		"max_number": 20
	},
	{
		"id": "small",
		"name": "Small",
		"min_age": 6,
		"max_age": 8,
		"ops": ["+", "−", "=", "×"],
		"max_number": 1000
	},
	{
		"id": "middle",
		"name": "Middle",
		"min_age": 9,
		"max_age": 11,
		"ops": ["+", "−", "=", "×", "÷", "(", ")"],
		"max_number": 0
	},
	{
		"id": "big",
		"name": "Big",
		"min_age": 12,
		"max_age": 14,
		"ops": ["+", "−", "=", "×", "÷", "(", ")", "^", "√", "%", "π"],
		"max_number": 0
	},
	{
		"id": "huge",
		"name": "Huge",
		"min_age": 15,
		"max_age": 16,
		"ops": ["+", "−", "=", "×", "÷", "(", ")", "^", "√", "%", "π", "i", "e", "!", "abs", "sin", "cos", "tan", "log", "ln"],
		"max_number": 0
	}
]

static func group_for_age(age: int) -> Dictionary:
	if age <= 5:
		return GROUPS[0]
	elif age <= 8:
		return GROUPS[1]
	elif age <= 11:
		return GROUPS[2]
	elif age <= 14:
		return GROUPS[3]
	else:
		return GROUPS[4]

static func is_number(token: String) -> bool:
	var s = token.strip_edges()
	if s == "π" or s == "e":
		return true
	var p = _parse_number(s)
	return p.get("ok", false)

static func display(text: String) -> String:
	if not text.begins_with("≈"):
		return text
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

static func merge(a: String, op: String, b: String) -> Dictionary:
	return eval_row([a, op, b])

static func split(text: String, op: String) -> Dictionary:
	if text.begins_with("≈") or text.contains("i"):
		return {"ok": false, "error": "can't split approximate or complex numbers"}
	var norm_op = "−" if op == "-" else op
	var num = _parse_number(text)
	if not num.get("ok", false):
		return {"ok": false, "error": "invalid number"}

	if norm_op == "×":
		if num.approx or num.im_n != 0 or num.re_d != 1:
			return {"ok": false, "error": "can only split whole numbers with ×"}
		var n: int = num.re_n
		if n <= 1:
			return {"ok": false, "error": str(n) + " can't be split with ×"}
		var p = -1
		if n % 2 == 0:
			p = 2
		else:
			var d = 3
			while d * d <= n:
				if n % d == 0:
					p = d
					break
				d += 2
		if p == -1:
			return {"ok": false, "error": str(n) + " is prime, it can't be split with ×"}
		var q: int = n / p
		return {"ok": true, "tokens": [str(q), "×", str(p)], "pulled": 2}

	elif norm_op == "+":
		if num.approx or num.im_n != 0 or num.re_d != 1:
			return {"ok": false, "error": "can only split integers with +"}
		var n: int = num.re_n
		if n <= 1:
			return {"ok": false, "error": str(n) + " can't be split with +"}
		return {"ok": true, "tokens": [str(n - 1), "+", "1"], "pulled": 2}

	elif norm_op == "−":
		if num.approx or num.im_n != 0 or num.re_d != 1:
			return {"ok": false, "error": "can only split integers with −"}
		var n: int = num.re_n
		return {"ok": true, "tokens": [str(n + 1), "−", "1"], "pulled": 2}

	elif norm_op == "÷":
		if num.approx or num.im_n != 0:
			return {"ok": false, "error": "can only split rationals with ÷"}
		if num.re_d > 1:
			return {"ok": true, "tokens": [str(num.re_n), "÷", str(num.re_d)], "pulled": 2}
		else:
			return {"ok": true, "tokens": [str(num.re_n * 2), "÷", "2"], "pulled": 2}

	elif norm_op == "^":
		if num.approx or num.im_n != 0 or num.re_d != 1:
			return {"ok": false, "error": "can only split integers with ^"}
		var n: int = num.re_n
		if n <= 1:
			return {"ok": false, "error": str(n) + " can't be split with ^"}
		var found_b = -1
		var found_k = -1
		var b = 2
		while b * b <= n:
			var temp = n
			var k = 0
			while temp % b == 0:
				temp /= b
				k += 1
			if temp == 1 and k >= 2:
				found_b = b
				found_k = k
				break
			b += 1
		if found_b != -1:
			return {"ok": true, "tokens": [str(found_b), "^", str(found_k)], "pulled": 2}
		return {"ok": false, "error": str(n) + " is not a perfect power, it can't be split with ^"}

	elif norm_op == "√":
		if num.approx or num.im_n != 0 or num.re_d != 1:
			return {"ok": false, "error": "can only split integers with √"}
		var n: int = num.re_n
		if n < 0:
			return {"ok": false, "error": "cannot split negative number with √"}
		var sq = _safe_mul(n, n)
		if not sq.ok:
			return {"ok": false, "error": "number too large to split with √"}
		return {"ok": true, "tokens": ["√", str(sq.val)], "pulled": 1}

	return {"ok": false, "error": "can't split with " + op}

static func eval_row(tokens: Array) -> Dictionary:
	var raw: Array = []
	for t in tokens:
		var s = str(t).strip_edges()
		if not s.is_empty():
			raw.append(s)

	if raw.is_empty():
		return {"ok": false, "error": "empty row"}

	if raw[-1] == "=":
		raw.pop_back()

	if raw.is_empty():
		return {"ok": false, "error": "empty row"}

	for s in raw:
		if s == "=":
			return {"ok": false, "error": "unexpected ="}

	# Normalize ASCII aliases
	for i in range(raw.size()):
		if raw[i] == "*":
			raw[i] = "×"
		elif raw[i] == "/":
			raw[i] = "÷"

	# Insert implicit multiplication
	var with_mul: Array = []
	for i in range(raw.size()):
		var tok: String = raw[i]
		if with_mul.size() > 0:
			var prev: String = with_mul[-1]
			if _can_precede_mul(prev) and _can_follow_mul(tok):
				with_mul.append("×")
		with_mul.append(tok)

	# Identify unary minus / plus
	var stream: Array = []
	for i in range(with_mul.size()):
		var tok: String = with_mul[i]
		if tok == "-" or tok == "−":
			var is_unary = false
			if stream.is_empty():
				is_unary = true
			else:
				var prev: String = stream[-1]
				if prev == "(" or _is_binary_op(prev) or _is_prefix_op(prev):
					is_unary = true
			if is_unary:
				stream.append("u−")
			else:
				stream.append("−")
		elif tok == "+":
			var is_unary = false
			if stream.is_empty():
				is_unary = true
			else:
				var prev: String = stream[-1]
				if prev == "(" or _is_binary_op(prev) or _is_prefix_op(prev):
					is_unary = true
			if is_unary:
				stream.append("u+")
			else:
				stream.append("+")
		else:
			stream.append(tok)

	# Shunting-yard evaluation
	var values: Array = []
	var ops: Array = []

	for tok in stream:
		if tok == "!":
			if values.is_empty():
				return {"ok": false, "error": "malformed row"}
			var v = values.pop_back()
			var res = _eval_factorial(v)
			if not res.ok: return res
			values.push_back(res.val)
		elif tok == "%":
			if values.is_empty():
				return {"ok": false, "error": "malformed row"}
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
				return {"ok": false, "error": "unbalanced parens"}
			ops.pop_back()
		elif _is_op(tok):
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
				return {"ok": false, "error": "unknown token: " + tok}
			values.push_back(parsed)

	while not ops.is_empty():
		var op: String = ops.pop_back()
		if op == "(":
			return {"ok": false, "error": "unbalanced parens"}
		var res = _eval_op(op, values)
		if not res.ok: return res

	if values.size() != 1:
		return {"ok": false, "error": "malformed row"}

	return {"ok": true, "text": _format_value(values[0])}

# --- Shunting-yard helpers ---

static func _can_precede_mul(tok: String) -> bool:
	return tok == ")" or tok == "!" or tok == "%" or is_number(tok)

static func _can_follow_mul(tok: String) -> bool:
	return tok == "(" or tok in ["√", "abs", "sin", "cos", "tan", "log", "ln"] or is_number(tok)

static func _is_binary_op(tok: String) -> bool:
	return tok in ["+", "−", "×", "÷", "^"]

static func _is_prefix_op(tok: String) -> bool:
	return tok in ["u−", "u+", "√", "abs", "sin", "cos", "tan", "log", "ln"]

static func _is_op(tok: String) -> bool:
	return _is_binary_op(tok) or _is_prefix_op(tok)

static func _op_prec(op: String) -> int:
	if op == "+" or op == "−":
		return 1
	elif op == "×" or op == "÷":
		return 2
	elif op in ["u−", "u+", "√", "abs", "sin", "cos", "tan", "log", "ln"]:
		return 3
	elif op == "^":
		return 4
	return 0

static func _op_assoc(op: String) -> int:
	# 0 = LEFT, 1 = RIGHT
	if op in ["u−", "u+", "√", "abs", "sin", "cos", "tan", "log", "ln", "^"]:
		return 1
	return 0

static func _eval_op(op: String, values: Array) -> Dictionary:
	if _is_prefix_op(op):
		if values.is_empty():
			return {"ok": false, "error": "missing operand for " + op}
		var val = values.pop_back()
		return _eval_unary(op, val, values)
	else:
		if values.size() < 2:
			return {"ok": false, "error": "missing operand for " + op}
		var b = values.pop_back()
		var a = values.pop_back()
		var res = _eval_binary(op, a, b)
		if not res.ok: return res
		values.push_back(res.val)
		return {"ok": true}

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
	return {"ok": false, "error": "unknown unary op: " + op}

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
	return {"ok": false, "error": "unknown binary op: " + op}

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
	var val = {"ok": true, "approx": true, "re": re, "im": im, "overflow": overflow}
	return _apply_snap(val)

static func _apply_snap(val: Dictionary) -> Dictionary:
	if not val.approx or val.get("overflow", false):
		return val
	var re_snapped = false
	var im_snapped = false
	var r_int = 0
	var i_int = 0
	if abs(val.re) < 9e14:
		var r = round(val.re)
		if abs(val.re - r) < 1e-9:
			r_int = int(r)
			re_snapped = true
	if abs(val.im) < 9e14:
		var i = round(val.im)
		if abs(val.im - i) < 1e-9:
			i_int = int(i)
			im_snapped = true
	if abs(val.im) < 1e-9:
		val.im = 0.0
		i_int = 0
		im_snapped = true
	if re_snapped and im_snapped:
		return _make_exact(r_int, 1, i_int, 1)
	elif re_snapped and val.im == 0.0:
		return _make_exact(r_int, 1, 0, 1)
	return val

# --- Safe integer arithmetic ---

static func _safe_add(a: int, b: int) -> Dictionary:
	if b > 0 and a > INT64_MAX - b: return {"ok": false}
	if b < 0 and a < INT64_MIN - b: return {"ok": false}
	return {"ok": true, "val": a + b}

static func _safe_sub(a: int, b: int) -> Dictionary:
	if b < 0 and a > INT64_MAX + b: return {"ok": false}
	if b > 0 and a < INT64_MIN + b: return {"ok": false}
	return {"ok": true, "val": a - b}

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
			if a == INT64_MIN or b == INT64_MIN: return {"ok": false}
			if a < INT64_MAX / b: return {"ok": false}
	return {"ok": true, "val": a * b}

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
	var re = _to_float_re(a) + _to_float_re(b)
	var im = _to_float_im(a) + _to_float_im(b)
	var ovf: bool = a.get("overflow", false) or b.get("overflow", false) or (not a.approx and not b.approx)
	return {"ok": true, "val": _make_approx(re, im, ovf)}

static func _sub(a: Dictionary, b: Dictionary) -> Dictionary:
	if not a.approx and not b.approx:
		var r = _rat_sub(a.re_n, a.re_d, b.re_n, b.re_d)
		var i = _rat_sub(a.im_n, a.im_d, b.im_n, b.im_d)
		if r.ok and i.ok:
			return {"ok": true, "val": _make_exact(r.n, r.d, i.n, i.d)}
	var re = _to_float_re(a) - _to_float_re(b)
	var im = _to_float_im(a) - _to_float_im(b)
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
	var re = a_re * b_re - a_im * b_im
	var im = a_re * b_im + a_im * b_re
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
	var denom = b_re * b_re + b_im * b_im
	if denom == 0.0:
		return {"ok": false, "error": "can't divide by 0"}
	var re = (a_re * b_re + a_im * b_im) / denom
	var im = (a_im * b_re - a_re * b_im) / denom
	var ovf: bool = a.get("overflow", false) or b.get("overflow", false) or (not a.approx and not b.approx)
	return {"ok": true, "val": _make_approx(re, im, ovf)}

static func _pow(a: Dictionary, b: Dictionary) -> Dictionary:
	var is_b_int = false
	var k = 0
	if not b.approx and b.im_n == 0 and b.re_d == 1:
		is_b_int = true
		k = b.re_n
	elif b.approx and b.im == 0.0 and abs(b.re) < 9e14 and abs(b.re - round(b.re)) < 1e-9:
		is_b_int = true
		k = int(round(b.re))

	if is_b_int:
		if k == 0:
			return {"ok": true, "val": _make_exact(1, 1, 0, 1)}
		if k < 0:
			if (not a.approx and a.re_n == 0 and a.im_n == 0) or (a.approx and a.re == 0.0 and a.im == 0.0):
				return {"ok": false, "error": "can't divide by 0"}
			var inv_b = _make_exact(-k, 1, 0, 1)
			var pos_res = _pow(a, inv_b)
			if not pos_res.ok: return pos_res
			return _div(_make_exact(1, 1, 0, 1), pos_res.val)
		# k > 0
		if not a.approx:
			if a.im_n == 0:
				if k <= 62:
					var cur_n = a.re_n
					var cur_d = a.re_d
					var res_n = 1
					var res_d = 1
					var p = k
					var ovf = false
					while p > 0:
						if p % 2 == 1:
							var m1 = _safe_mul(res_n, cur_n)
							var m2 = _safe_mul(res_d, cur_d)
							if not m1.ok or not m2.ok:
								ovf = true
								break
							res_n = m1.val
							res_d = m2.val
						p /= 2
						if p > 0:
							var s1 = _safe_mul(cur_n, cur_n)
							var s2 = _safe_mul(cur_d, cur_d)
							if not s1.ok or not s2.ok:
								ovf = true
								break
							cur_n = s1.val
							cur_d = s2.val
					if not ovf:
						return {"ok": true, "val": _make_exact(res_n, res_d, 0, 1)}
			else:
				if k <= 50:
					var cur = a
					var res = _make_exact(1, 1, 0, 1)
					var p = k
					var ovf = false
					while p > 0:
						if p % 2 == 1:
							var m = _mul(res, cur)
							if m.val.approx:
								ovf = true
								break
							res = m.val
						p /= 2
						if p > 0:
							var s = _mul(cur, cur)
							if s.val.approx:
								ovf = true
								break
							cur = s.val
					if not ovf:
						return {"ok": true, "val": res}

	# Float complex power: A^B = exp(B * ln(A))
	var a_re = _to_float_re(a)
	var a_im = _to_float_im(a)
	var b_re = _to_float_re(b)
	var b_im = _to_float_im(b)
	if a_re == 0.0 and a_im == 0.0:
		if b_re > 0.0:
			return {"ok": true, "val": _make_exact(0, 1, 0, 1)}
		else:
			return {"ok": false, "error": "can't divide by 0"}
	var r = sqrt(a_re * a_re + a_im * a_im)
	var theta = atan2(a_im, a_re)
	var ln_r = log(r)
	var u = b_re * ln_r - b_im * theta
	var v = b_im * ln_r + b_re * theta
	var mag = exp(u)
	var re = mag * cos(v)
	var im = mag * sin(v)
	return {"ok": true, "val": _make_approx(re, im)}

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
	var r = sqrt(a * a + b * b)
	var theta = atan2(b, a)
	var s = sqrt(r)
	return {"ok": true, "val": _make_approx(s * cos(theta / 2.0), s * sin(theta / 2.0))}

static func _eval_abs(val: Dictionary) -> Dictionary:
	if not val.approx and val.im_n == 0:
		return {"ok": true, "val": _make_exact(abs(val.re_n), val.re_d, 0, 1)}
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	return {"ok": true, "val": _make_approx(sqrt(a * a + b * b), 0.0)}

static func _eval_sin(val: Dictionary) -> Dictionary:
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if b == 0.0:
		return {"ok": true, "val": _make_approx(sin(a), 0.0)}
	var re = sin(a) * ((exp(b) + exp(-b)) / 2.0)
	var im = cos(a) * ((exp(b) - exp(-b)) / 2.0)
	return {"ok": true, "val": _make_approx(re, im)}

static func _eval_cos(val: Dictionary) -> Dictionary:
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if b == 0.0:
		return {"ok": true, "val": _make_approx(cos(a), 0.0)}
	var re = cos(a) * ((exp(b) + exp(-b)) / 2.0)
	var im = -sin(a) * ((exp(b) - exp(-b)) / 2.0)
	return {"ok": true, "val": _make_approx(re, im)}

static func _eval_tan(val: Dictionary) -> Dictionary:
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if b == 0.0:
		var c = cos(a)
		if abs(c) < 1e-15:
			return {"ok": false, "error": "undefined"}
		return {"ok": true, "val": _make_approx(tan(a), 0.0)}
	var s_re = sin(a) * ((exp(b) + exp(-b)) / 2.0)
	var s_im = cos(a) * ((exp(b) - exp(-b)) / 2.0)
	var c_re = cos(a) * ((exp(b) + exp(-b)) / 2.0)
	var c_im = -sin(a) * ((exp(b) - exp(-b)) / 2.0)
	var denom = c_re * c_re + c_im * c_im
	if denom == 0.0:
		return {"ok": false, "error": "undefined"}
	return {"ok": true, "val": _make_approx((s_re * c_re + s_im * c_im) / denom, (s_im * c_re - s_re * c_im) / denom)}

static func _eval_log(val: Dictionary) -> Dictionary:
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if a == 0.0 and b == 0.0:
		return {"ok": false, "error": "log of 0"}
	var r = sqrt(a * a + b * b)
	var theta = atan2(b, a)
	var ln10 = log(10.0)
	return {"ok": true, "val": _make_approx(log(r) / ln10, theta / ln10)}

static func _eval_ln(val: Dictionary) -> Dictionary:
	var a = _to_float_re(val)
	var b = _to_float_im(val)
	if a == 0.0 and b == 0.0:
		return {"ok": false, "error": "log of 0"}
	var r = sqrt(a * a + b * b)
	var theta = atan2(b, a)
	return {"ok": true, "val": _make_approx(log(r), theta)}

static func _eval_percent(val: Dictionary) -> Dictionary:
	if not val.approx:
		var r = _rat_div(val.re_n, val.re_d, 100, 1)
		var i = _rat_div(val.im_n, val.im_d, 100, 1)
		if r.ok and i.ok:
			return {"ok": true, "val": _make_exact(r.n, r.d, i.n, i.d)}
	return {"ok": true, "val": _make_approx(_to_float_re(val) / 100.0, _to_float_im(val) / 100.0)}

static func _eval_factorial(val: Dictionary) -> Dictionary:
	if val.approx or val.im_n != 0 or val.re_d != 1 or val.re_n < 0:
		return {"ok": false, "error": "factorial of non-integer"}
	if val.re_n > 20:
		return {"ok": false, "error": "factorial > 20"}
	var f = 1
	for i in range(2, val.re_n + 1):
		f *= i
	return {"ok": true, "val": _make_exact(f, 1, 0, 1)}

# --- Parsing and Formatting ---

static func _parse_component(c: String) -> Dictionary:
	c = c.strip_edges()
	if c.contains("/"):
		var parts = c.split("/")
		if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
			var d = int(parts[1])
			if d == 0: return {"ok": false}
			return {"ok": true, "approx": false, "n": int(parts[0]), "d": d}
		return {"ok": false}
	elif c.contains(".") or c.contains("e") or c.contains("E"):
		if c.is_valid_float():
			return {"ok": true, "approx": true, "f": float(c)}
		return {"ok": false}
	elif c.is_valid_int():
		return {"ok": true, "approx": false, "n": int(c), "d": 1}
	return {"ok": false}

static func _parse_number(s: String) -> Dictionary:
	s = s.strip_edges()
	s = s.replace("−", "-")
	var is_approx = false
	if s.begins_with("≈"):
		is_approx = true
		s = s.substr(1).strip_edges()
	if s == "π":
		return _make_approx(PI, 0.0)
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
		var re_str = String.num_scientific(val.re) if (abs(val.re) >= 1e16 or (abs(val.re) < 1e-4 and val.re != 0.0)) else str(val.re)
		var im_abs = abs(val.im)
		var im_s = String.num_scientific(val.im) if (im_abs >= 1e16 or (im_abs < 1e-4 and val.im != 0.0)) else str(val.im)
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
