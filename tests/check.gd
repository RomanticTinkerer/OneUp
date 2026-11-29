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
	_check(Maths.OPERATORS.size() == 22, "OPERATORS size 22 (got %d)" % Maths.OPERATORS.size())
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

	_math_rules()

	if _fails == 0:
		print("all good")
		quit(0)
	else:
		print("check: %d failed" % _fails)
		quit(1)

## Real math rules. Kids learn from these answers.
func _math_rules() -> void:
	for pair in [
			# float noise becomes the exact answer
			["sin ( π ÷ 6 )", "1/2"], ["cos ( π ÷ 3 )", "1/2"], ["tan ( π ÷ 4 )", "1"], ["√ 2 × √ 2", "2"],
			["( √ 3 ) ^ 2", "3"], ["φ ^ 2 − φ", "1"], ["sin τ", "0"], ["cos τ", "1"], ["sin ( 100 × π )", "0"],
			["√ 8 − 2 × √ 2", "0"], ["log 1000", "3"], ["ln ( e ^ 2 )", "2"], ["e ^ ( i × π ÷ 2 )", "i"],
			# fraction powers
			["4 ^ ( 1 ÷ 2 )", "2"], ["8 ^ ( 1 ÷ 3 )", "2"], ["27 ^ ( 2 ÷ 3 )", "9"], ["1/4 ^ 0.5", "1/2"],
			["( 4 ÷ 9 ) ^ ( -1 ÷ 2 )", "3/2"], ["-4 ^ 1/2", "2i"], ["√ -4", "2i"], ["-4 ^ 3/2", "-8i"],
			["-4 ^ 1/4", "1+i"], ["2 ^ -1", "1/2"], ["0 ^ 0", "1"], ["0 ^ 1/2", "0"],
			# precedence, percent, factorial, size
			["2 ^ 3 ^ 2", "512"], ["( − 2 ) ^ 2", "4"], ["6 ÷ 2 ( 1 + 2 )", "9"], ["200 × 10 %", "20"],
			["0 !", "1"], ["abs 3+4i", "5"], ["abs -3/4", "3/4"]]:
		_eq(Array(str(pair[0]).split(" ")), pair[1])

	for pair in [
			["0 ^ -1", "can't divide by 0"], ["0 ^ -1/2", "can't divide by 0"], ["0 ^ i", "0 to that power has no answer"],
			["1 ÷ sin π", "can't divide by 0"], ["tan ( π ÷ 2 )", "tan has no answer there"],
			["tan ( 101 × π ÷ 2 )", "tan has no answer there"], ["log 0", "log of 0 has no answer"],
			["ln 0", "ln of 0 has no answer"], ["e ^ -1000", "that number is too small"],
			["10 ^ -200 × 10 ^ -200", "that number is too small"], ["-1 !", "! only works on whole numbers like 0, 1, 2"],
			["1/2 !", "! only works on whole numbers like 0, 1, 2"], ["( 2 ) -3", "put an operator before -3"],
			["π -3", "put an operator before -3"]]:
		_err(Array(str(pair[0]).split(" ")), pair[1])

	# not whole or simple: these must stay ≈, and show the right value
	for pair in [["e ^ -30", "≈9.35762e-14"], ["sin ( 10 ^ -10 )", "≈1e-10"], ["π + i ÷ 10 ^ 10", "≈3.14159+1e-10i"],
			["√ 1000000000000000001", "≈1e+09"], ["ln -1", "≈3.14159i"], ["i ^ i", "≈0.20788"],
			["( -8 ) ^ ( 1 ÷ 3 )", "≈1+1.73205i"], ["1 ÷ 2 π", "≈1.5708"], ["abs 1+i", "≈1.41421"], ["τ", "≈6.28319"]]:
		var shown := Maths.display(Maths.eval_row(Array(str(pair[0]).split(" "))).get("text", ""))
		# 1e9 can be written either way by the 6-figure formatter
		_check(shown == pair[1] or (pair[1] == "≈1e+09" and shown.begins_with("≈1")), "%s shows %s (got %s)" % [pair[0], pair[1], shown])
	_check(Maths.merge("√", "×", "2").get("ok", false) == false, "an operator isn't a number")

	# ≈ numbers keep every digit when stored, so merging them back is still right
	var root3: String = Maths.eval_row(["√", "3"]).text
	_eq([root3, "^", "2"], "3")
	var sixth: String = Maths.eval_row(["π", "÷", "6"]).text
	_eq(["sin", sixth], "1/2")
	_check(Maths.display("-0") == "0" and Maths.display("−0.0") == "0", "−0 shows as 0")

	# split then merge gives the number back, for every op
	var broken: Array = []
	for n in range(-30, 101):
		for text in [str(n), str(n) + "/7"]:
			for op in ["+", "−", "×", "÷", "^", "√"]:
				var parts := Maths.split(text, op)
				if parts.ok and Maths.eval_row(parts.tokens).get("text") != Maths.eval_row([text]).text:
					broken.append([text, op])
	_check(broken.is_empty(), "split round trips (broken: %s)" % str(broken))

	# constants and one-number operations
	for name in Maths.CONSTANT_NAMES:
		var symbol: String = Maths.CONSTANT_NAMES[name]
		_check(Maths.is_number(symbol), "%s is a number" % symbol)
		_check(Maths.OPERATORS.any(func(o): return o.id == symbol), "%s is in OPERATORS" % symbol)
	for op in ["√", "abs", "sin", "cos", "tan", "log", "ln", "!", "%"]:
		_check(Maths.is_unary(op), "%s is unary" % op)
	for op in ["+", "−", "×", "÷", "^", "=", "(", ")", "π", "e", "τ", "φ", "i"]:
		_check(not Maths.is_unary(op), "%s is not unary" % op)
	_check(Maths.apply_unary("abs", "-3/4") == {"ok": true, "text": "3/4"}, "apply abs")
	_check(Maths.apply_unary("!", "5") == {"ok": true, "text": "120"}, "apply !")
	_check(Maths.apply_unary("%", "50").get("text") == "1/2", "apply %")
	_check(Maths.apply_unary("√", "-4").get("text") == "2i", "apply √")
	for bad in [["!", "-1"], ["+", "1"], ["π", "1"], ["√", "×"], ["ln", "0"]]:
		var r := Maths.apply_unary(bad[0], bad[1])
		_check(not r.ok and r.has("error"), "apply %s %s fails (got %s)" % [bad[0], bad[1], r])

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
