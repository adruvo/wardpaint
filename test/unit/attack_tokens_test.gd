extends GdUnitTestSuite
## AttackTokens: at most a few creatures hold an attack token at once; taking twice is
## harmless and a released token is free for the next creature.


func test_default_limit_is_three_attackers() -> void:
	var tokens: AttackTokens = AttackTokens.new()
	assert_int(tokens.limit).is_equal(3)
	assert_bool(tokens.take(1)).is_true()
	assert_bool(tokens.take(2)).is_true()
	assert_bool(tokens.take(3)).is_true()
	assert_bool(tokens.take(4)).is_false()
	assert_int(tokens.count()).is_equal(3)
	assert_bool(tokens.holds(4)).is_false()


func test_a_holder_taking_again_keeps_its_token_without_using_another() -> void:
	var tokens: AttackTokens = AttackTokens.new(2)
	assert_bool(tokens.take(7)).is_true()
	assert_bool(tokens.take(7)).is_true()
	assert_int(tokens.count()).is_equal(1)
	assert_bool(tokens.take(8)).is_true()
	assert_bool(tokens.take(7)).is_true()
	assert_int(tokens.count()).is_equal(2)


func test_release_frees_a_slot_for_a_waiting_creature() -> void:
	var tokens: AttackTokens = AttackTokens.new(1)
	assert_bool(tokens.take(1)).is_true()
	assert_bool(tokens.take(2)).is_false()
	tokens.release(1)
	assert_bool(tokens.holds(1)).is_false()
	assert_bool(tokens.take(2)).is_true()
	assert_bool(tokens.holds(2)).is_true()


func test_releasing_a_creature_without_a_token_changes_nothing() -> void:
	var tokens: AttackTokens = AttackTokens.new(2)
	tokens.take(1)
	tokens.release(5)
	assert_int(tokens.count()).is_equal(1)
	assert_bool(tokens.holds(1)).is_true()


func test_clear_drops_every_holder() -> void:
	var tokens: AttackTokens = AttackTokens.new(3)
	tokens.take(1)
	tokens.take(2)
	tokens.clear()
	assert_int(tokens.count()).is_equal(0)
	assert_bool(tokens.holds(1)).is_false()
	assert_bool(tokens.take(3)).is_true()


func test_a_zero_limit_never_grants_a_token() -> void:
	var tokens: AttackTokens = AttackTokens.new(0)
	assert_bool(tokens.take(1)).is_false()
	assert_int(tokens.count()).is_equal(0)
