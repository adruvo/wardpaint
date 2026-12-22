class_name RunClock
extends RefCounted
## Time of a run as the HUD and the results card show it: m:ss.cc.


static func format(milliseconds: int) -> String:
	var total: int = maxi(milliseconds, 0)
	var minutes: int = total / 60000
	var seconds: int = (total / 1000) % 60
	var hundredths: int = (total / 10) % 100
	return "%d:%02d.%02d" % [minutes, seconds, hundredths]
