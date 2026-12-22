class_name Num
extends RefCounted
## Big-number formatting: 1.23K, 4.5M ... then scientific notation.

const SUFFIXES := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]


static func fmt(x: float) -> String:
	if is_inf(x):
		return "--"
	if x < 0.0:
		return "-" + fmt(-x)
	if x < 1000.0:
		if x < 10.0 and x != floor(x):
			return "%.1f" % x
		return str(int(floor(x)))
	var tier := int(floor(log(x) / log(1000.0)))
	if tier >= SUFFIXES.size():
		return "%.2e" % x
	var scaled := x / pow(1000.0, tier)
	if scaled >= 100.0:
		return "%d%s" % [int(scaled), SUFFIXES[tier]]
	if scaled >= 10.0:
		return "%.1f%s" % [scaled, SUFFIXES[tier]]
	return "%.2f%s" % [scaled, SUFFIXES[tier]]


static func money(x: float) -> String:
	return "$" + fmt(x)


static func pct(x: float, decimals: int = 0) -> String:
	return ("%." + str(decimals) + "f%%") % (x * 100.0)


static func duration(seconds: float) -> String:
	var s := int(seconds)
	if s < 60:
		return "%ds" % s
	if s < 3600:
		return "%dm %ds" % [s / 60, s % 60]
	return "%dh %dm" % [s / 3600, (s % 3600) / 60]
