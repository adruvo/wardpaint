class_name AutoplayResults
extends RefCounted
## The time trial results card with its board panel, over the menu: a local board seeded
## with rivals in memory (nothing written), the run placed fourth.


func show_card(host: Node) -> void:
	var backend: NullBackend = NullBackend.new()
	backend.initialize()
	backend.define_board(TimeTrialRules.board_of(&"last_lantern"), true, true)
	var rivals: PackedStringArray = ["Zuzka", "Matej", "Bohdana", "Ondrej", "Kvetka"]
	for index: int in rivals.size():
		backend.add_local_score(
			TimeTrialRules.board_of(&"last_lantern"),
			"r%d" % index,
			rivals[index],
			371_000 + index * 9_000
		)
	var card: ResultsCard = ResultsCard.new()
	card.title_key = "LEVEL_LAST_LANTERN"
	card.new_best = true
	card.stamped = true
	card.rows = [
		["RESULTS_TIME", RunClock.format(394_250) + "  *"],
		["RESULTS_BEST", RunClock.format(394_250)],
		["RESULTS_PAR", RunClock.format(410_000)],
		["RESULTS_KILLS", "31 / 34"],
		["RESULTS_SECRETS", "2 / 3"],
		["RESULTS_SKETCH", tr("RESULTS_YES")],
		["RESULTS_DEATHS", "0"],
		["RESULTS_DIFFICULTY", tr("DIFFICULTY_SHEPHERD")],
	]
	var board: TrialBoard = TrialBoard.new(backend, &"last_lantern")
	card.board = board
	host.get_tree().current_scene.add_child(card)
	board.submit(394_250, 410_000, 1)
	# The rows count up one after another; the stamp lands after the last.
	await host.get_tree().create_timer(5.0, true, false, true).timeout
	await host.call("shot", "results_trial")
	card.queue_free()
	await host.get_tree().create_timer(0.3, true, false, true).timeout
