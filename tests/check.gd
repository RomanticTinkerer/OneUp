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

	# presets
	_check(Maths.preset("counting").get("max_number") == 20 and Maths.preset("nope") == {}, "preset() finds by id, {} if unknown")
	var times: Array = Maths.preset("times").ops
	_check(Maths.preset_label("times", ["×", "−", "+"]) == "Times", "same ops in any order, = optional, keep the name")
	_check(Maths.preset_label("times", times + ["÷"]) == "Custom", "an extra op shows Custom")
	_check(Maths.preset_label("counting", times) == "Custom", "another preset's ops show Custom")
	_check(Maths.preset_label("", times) == "Custom", "no preset shows Custom")
	for i in range(1, Maths.PRESETS.size()):
		var before: Array = Maths.PRESETS[i - 1].ops
		_check(before.all(func(o): return Maths.PRESETS[i].ops.has(o)), "%s keeps the earlier ops" % Maths.PRESETS[i].name)
	_check(Maths.OPERATORS.all(func(o): return Maths.preset(o.preset).ops.has(o.id)), "every operator names its preset")

	# Constants & helpers
	_check(Maths.is_number("12") and Maths.is_number("-3") and Maths.is_number("1/2"), "is_number basic rationals")
	_check(Maths.is_number("π") and Maths.is_number("e") and Maths.is_number("i"), "is_number constants")
	_check(not Maths.is_number("+") and not Maths.is_number("sin"), "is_number operators false")
	_check(Maths.OPERATORS.size() == 20, "OPERATORS size 20 (got %d)" % Maths.OPERATORS.size())
	_check(Maths.PRESETS.size() == 5, "PRESETS size 5 (got %d)" % Maths.PRESETS.size())

	# huge number text: parses, goes ≈, no engine errors
	var huge := "99999999999999999999"
	_check(Maths.is_number(huge) and Maths.display(Maths.eval_row([huge]).get("text", "")) == "≈1e+20", "huge typed number goes ≈")
	_check(Maths.display("≈123456789012345678901") == "≈1.23457e+20", "huge ≈ text displays")
	_check(Maths.is_number("1/" + huge) and Maths.is_number("-9223372036854775808"), "huge fraction and int64 min parse")
	_check(not Maths.is_number("9".repeat(2000)) and not Maths.is_number("1e999"), "past float range is not a number")

	# decimals are exact
	_eq(["1.5"], "3/2")
	_eq(["1.5", "+", "1"], "5/2")
	_eq(["0.1", "+", "0.2"], "3/10")
	_eq(["-.25", "×", "4"], "-1")
	_eq(["2.50000000000000000000000"], "5/2")

	# fuzz and review regressions
	_eq(["2", "^", "−", "2"], "1/4")
	_eq(["2", "^", "√", "4"], "4")
	_eq(["√", "(", "4", ")", "^", "2"], "4")
	_eq(["−", "(", "2", ")", "^", "2"], "-4")
	_eq(["(", "−", "2", ")", "^", "100"], "≈1.2676506002282294e+30")
	_eq(["−1", "^", "1000000000000001"], "-1")
	_eq(["10", "^", "200", "÷", "(", "10", "^", "200", ")"], "≈1.0")
	_eq(["9223372036854775807", "÷", "9223372036854775807"], "1")

	# splits that used to hang or wrap around
	_split_err("9223372036854775783", "×", "too big")
	_split_err("999999999989", "×", "prime")
	_split_err("9223372036854775783", "^", "can't be split")
	_split_err("9223372036854775807", "−", "too big")
	_split_err("9223372036854775807", "÷", "too big")
	var sp = Maths.split("4611686018427387904", "^")
	_check(sp.get("tokens") == ["2", "^", "62"], "big perfect power splits (got %s)" % str(sp))

	# errors a 9 year old can read
	_err(["1", "+"], "+ needs a number on both sides")
	_err(["√"], "√ needs a number after it")
	_err(["3", "+", "!", "2"], "! needs a number before it")
	_err(["(", ")"], "( ) needs a number inside")
	_err(["(", "1"], "a ( is missing its )")
	_err(["1", ")"], "a ) is missing its (")
	_err(["1/0"], "can't divide by 0")
	_err(["1e999"], "that number is too big")
	_err(["10", "^", "999"], "that number is too big")
	_err(["1", "÷", "(", "10", "^", "999", ")"], "that number is too big")
	_err(["cat"], "I don't know what cat means")

	# implicit multiply needs a constant, brackets or a function on one side
	_err(["2", "3"], "put an operator between 2 and 3")
	_err(["2", "-3"], "put an operator between 2 and -3")
	_err(["1/2", "4", "="], "put an operator between 1/2 and 4")
	_err(["1", "+", "2", "3"], "put an operator between 2 and 3")
	_err(["5", "!", "3"], "put an operator between 5! and 3")
	_eq(["2", "(", "3", ")"], "6")
	_eq(["(", "1", ")", "(", "2", ")"], "2")
	_eq(["(", "2", ")", "3"], "6")
	_eq(["i", "2"], "2i")
	_eq(["2", "i"], "2i")
	_eq(["2", "√", "9"], "6")
	_eq(["√", "9", "2"], "6")
	_eq(["2", "-", "3"], "-1")
	for row in [["2", "π"], ["π", "2"], ["2", "e"], ["2", "sin", "π"]]:
		var im_r = Maths.eval_row(row)
		_check(im_r.get("ok", false), "%s multiplies (got %s)" % [" ".join(row), str(im_r)])

	# fractions as decimals only changes what is shown
	for pair in [["1/2", "0.5"], ["-3/4", "-0.75"], ["1/3", "≈0.333333"], ["-2/3", "≈-0.666667"],
			["201/100", "2.01"], ["1/1024", "0.0009765625"], ["7", "7"], ["2+3i", "2+3i"],
			["1/2+i", "0.5+i"], ["1/2-1/4i", "0.5-0.25i"], ["-1/2i", "-0.5i"], ["1+1/3i", "≈1+0.333333i"],
			["≈1.5", "≈1.5"], ["π", "π"], ["e", "e"], ["÷", "÷"], ["sin", "sin"], ["=", "="], ["(", "("]]:
		var shown := Maths.display(pair[0], true)
		_check(shown == pair[1], "decimals: %s shows %s (got %s)" % [pair[0], pair[1], shown])
	_check(Maths.display("1/2") == "1/2", "fractions stay fractions by default")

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

func _eq(row: Array, want: String) -> void:
	var r = Maths.eval_row(row)
	_check(r.get("text", "") == want, "%s = %s (got %s)" % [" ".join(row), want, str(r)])

func _err(row: Array, want: String) -> void:
	var r = Maths.eval_row(row)
	_check(r.get("error", "") == want, "%s says %s (got %s)" % [" ".join(row), want, str(r)])

func _split_err(text: String, op: String, want: String) -> void:
	var r = Maths.split(text, op)
	_check(str(r.get("error", "")).contains(want), "split %s %s says %s (got %s)" % [text, op, want, str(r)])
