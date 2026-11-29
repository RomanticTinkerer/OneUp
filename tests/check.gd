extends SceneTree

const Maths = preload("res://math.gd")

var _fails = 0

func _init() -> void:
	print("Running math check...")

	# 1+1=2
	var r = Maths.eval_row(["1", "+", "1"])
	_check(r.get("ok") and r.get("text") == "2", "1+1=2 (got %s)" % str(r))

	# Trailing = allowed
	r = Maths.eval_row(["1", "+", "1", "="])
	_check(r.get("ok") and r.get("text") == "2", "1+1= with trailing = (got %s)" % str(r))

	# 1/3+1/6=1/2
	r = Maths.eval_row(["1/3", "+", "1/6"])
	_check(r.get("ok") and r.get("text") == "1/2", "1/3+1/6=1/2 (got %s)" % str(r))

	# 2+3×4=14
	r = Maths.eval_row(["2", "+", "3", "×", "4"])
	_check(r.get("ok") and r.get("text") == "14", "2+3×4=14 (got %s)" % str(r))

	# ( 2 + 3 ) × 4 = 20
	r = Maths.eval_row(["(", "2", "+", "3", ")", "×", "4"])
	_check(r.get("ok") and r.get("text") == "20", "( 2 + 3 ) × 4 = 20 (got %s)" % str(r))

	# −2^2=-4
	r = Maths.eval_row(["−", "2", "^", "2"])
	_check(r.get("ok") and r.get("text") == "-4", "−2^2=-4 (got %s)" % str(r))

	# 2 π ≈ 6.28319
	r = Maths.eval_row(["2", "π"])
	var d = Maths.display(r.get("text", ""))
	_check(r.get("ok") and d == "≈6.28319", "2 π ≈ 6.28319 (got %s, display %s)" % [str(r), d])

	# √4=2
	r = Maths.eval_row(["√", "4"])
	_check(r.get("ok") and r.get("text") == "2", "√4=2 (got %s)" % str(r))

	# √2 display ≈1.41421
	r = Maths.eval_row(["√", "2"])
	d = Maths.display(r.get("text", ""))
	_check(r.get("ok") and d == "≈1.41421", "√2 display ≈1.41421 (got %s, display %s)" % [str(r), d])

	# i × i = -1
	r = Maths.eval_row(["i", "×", "i"])
	_check(r.get("ok") and r.get("text") == "-1", "i × i = -1 (got %s)" % str(r))

	# √(−1) → i
	r = Maths.eval_row(["√", "(", "−", "1", ")"])
	_check(r.get("ok") and r.get("text") == "i", "√(−1) -> i (got %s)" % str(r))
	r = Maths.eval_row(["√", "-1"])
	_check(r.get("ok") and r.get("text") == "i", "√-1 -> i (got %s)" % str(r))

	# e^(iπ)+1 = 0
	r = Maths.eval_row(["e", "^", "(", "i", "×", "π", ")", "+", "1"])
	_check(r.get("ok") and r.get("text") == "0", "e^(iπ)+1 = 0 (got %s)" % str(r))
	r = Maths.eval_row(["e", "^", "(", "i", "π", ")", "+", "1"])
	_check(r.get("ok") and r.get("text") == "0", "e^(iπ)+1 = 0 implicit mul (got %s)" % str(r))

	# sin π = 0
	r = Maths.eval_row(["sin", "π"])
	_check(r.get("ok") and r.get("text") == "0", "sin π = 0 (got %s)" % str(r))

	# 5 !=120
	r = Maths.eval_row(["5", "!"])
	_check(r.get("ok") and r.get("text") == "120", "5 !=120 (got %s)" % str(r))

	# 50 % = 1/2
	r = Maths.eval_row(["50", "%"])
	_check(r.get("ok") and r.get("text") == "1/2", "50 %% = 1/2 (got %s)" % str(r))

	# divide by zero error
	r = Maths.eval_row(["1", "÷", "0"])
	_check(not r.get("ok", false) and r.get("error", "").contains("divide by 0"), "divide by zero error (got %s)" % str(r))

	# 1 + = error
	r = Maths.eval_row(["1", "+", "="])
	_check(not r.get("ok", false), "1 + = error (got %s)" % str(r))

	# 9223372036854775807 + 1 becomes approximate (no wrap)
	r = Maths.eval_row(["9223372036854775807", "+", "1"])
	_check(r.get("ok", false) and str(r.get("text", "")).begins_with("≈") and not str(r.get("text", "")).contains("-"),
		"9223372036854775807 + 1 becomes approx without wrap (got %s)" % str(r))

	# split 8 under × → 4 × 2
	var s = Maths.split("8", "×")
	_check(s.get("ok") and s.get("tokens") == ["4", "×", "2"] and s.get("pulled") == 2,
		"split 8 under × -> 4 × 2, pulled 2 (got %s)" % str(s))

	# split 7 under × fails
	s = Maths.split("7", "×")
	_check(not s.get("ok", false) and s.get("error", "").contains("prime"),
		"split 7 under × fails (got %s)" % str(s))

	# split 3 under +
	s = Maths.split("3", "+")
	_check(s.get("ok") and s.get("tokens") == ["2", "+", "1"] and s.get("pulled") == 2,
		"split 3 under + (got %s)" % str(s))

	# split-then-merge round trips for every op
	# ×
	var s_mul = Maths.split("8", "×")
	var m_mul = Maths.merge(s_mul.tokens[0], s_mul.tokens[1], s_mul.tokens[2])
	_check(m_mul.get("ok") and m_mul.get("text") == "8", "split-then-merge × round trips (got %s)" % str(m_mul))

	# +
	var s_add = Maths.split("3", "+")
	var m_add = Maths.merge(s_add.tokens[0], s_add.tokens[1], s_add.tokens[2])
	_check(m_add.get("ok") and m_add.get("text") == "3", "split-then-merge + round trips (got %s)" % str(m_add))

	# −
	var s_sub = Maths.split("5", "−")
	var m_sub = Maths.merge(s_sub.tokens[0], s_sub.tokens[1], s_sub.tokens[2])
	_check(m_sub.get("ok") and m_sub.get("text") == "5", "split-then-merge − round trips (got %s)" % str(m_sub))

	# ÷ (fraction and whole)
	var s_div_whole = Maths.split("3", "÷")
	var m_div_whole = Maths.merge(s_div_whole.tokens[0], s_div_whole.tokens[1], s_div_whole.tokens[2])
	_check(m_div_whole.get("ok") and m_div_whole.get("text") == "3", "split-then-merge ÷ whole round trips (got %s)" % str(m_div_whole))

	var s_div_frac = Maths.split("1/2", "÷")
	var m_div_frac = Maths.merge(s_div_frac.tokens[0], s_div_frac.tokens[1], s_div_frac.tokens[2])
	_check(m_div_frac.get("ok") and m_div_frac.get("text") == "1/2", "split-then-merge ÷ fraction round trips (got %s)" % str(m_div_frac))

	# ^
	var s_pow = Maths.split("8", "^")
	var m_pow = Maths.merge(s_pow.tokens[0], s_pow.tokens[1], s_pow.tokens[2])
	_check(m_pow.get("ok") and m_pow.get("text") == "8", "split-then-merge ^ round trips (got %s)" % str(m_pow))

	# √
	var s_sqrt = Maths.split("3", "√")
	var m_sqrt = Maths.eval_row(s_sqrt.tokens)
	_check(m_sqrt.get("ok") and m_sqrt.get("text") == "3", "split-then-merge √ round trips (got %s)" % str(m_sqrt))

	# group_for_age(4).id == "tiny"
	var g4 = Maths.group_for_age(4)
	_check(g4.get("id") == "tiny", "group_for_age(4).id == tiny (got %s)" % str(g4))

	# Constants & helpers
	_check(Maths.is_number("12") and Maths.is_number("-3") and Maths.is_number("1/2"), "is_number basic rationals")
	_check(Maths.is_number("π") and Maths.is_number("e") and Maths.is_number("i"), "is_number constants")
	_check(not Maths.is_number("+") and not Maths.is_number("sin"), "is_number operators false")
	_check(Maths.OPERATORS.size() == 20, "OPERATORS size 20 (got %d)" % Maths.OPERATORS.size())
	_check(Maths.GROUPS.size() == 5, "GROUPS size 5 (got %d)" % Maths.GROUPS.size())

	if _fails == 0:
		print("all good")
		quit(0)
	else:
		print("check: %d failed" % _fails)
		quit(1)

func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok   ", msg)
	else:
		_fails += 1
		print("  FAIL ", msg)
