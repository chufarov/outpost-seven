extends SceneTree
# Fixture: previous brew is complete; subsequent drink/refill/filter operations
# use real scene targets and transactions. No first-day completion is asserted.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage08_repeat_coffee.json"
	g.state.bed=4;g.player.active=true
	g.state.brew_started=true;g.state.brew_progress=1.;g.state.coffee_level=.6
	g.state.filter_in=true;g.state.grounds_in=true;g.state.jug_water=0.;g.state.water=0.
	g.state.slots.holder="brewer";g.state.transforms.holder=[1.76,1.27,-1.86]
	g.state.slots.paper="inside";g.state.slots.mug="plate";g.state.transforms.mug=[1.76,1.048,-1.855]
	g.state.call_emitted=true;g.state.events.append("call_started")
	g.refresh();await physics_frame
	await g.qa_at("mug","interact","pick")
	await g.qa_at("sink","primary","empty_mug")
	g.check(g.state.coffee_level==0.,"old coffee can be emptied")
	await g.qa_at("faucet","interact","toggle_tap")
	g.check(g.state.tap_on,"tap actually opens")
	await g.qa_at("sink","primary","fill_mug_water")
	g.check(g.state.mug_water==1. and g.state.coffee_level==0.,"mug can contain water instead of coffee")
	await g.qa_at("sink","primary","empty_mug")
	await g.qa_at("plate","place","place_plate")
	await g.qa_at("holder","interact","clean_filter")
	g.check(g.state.held=="holder" and not g.state.filter_in and not g.state.grounds_in and not g.state.brew_started and g.state.brew_progress==0.,"used filter cleared for repeat brew")
	await g.qa_at("prep","place","place_prep")
	await g.qa_at("paper","interact","pick")
	await g.qa_at("holder","interact","insert_filter")
	await g.qa_at("spoon","interact","pick")
	await g.qa_at("jar","primary","scoop")
	await g.qa_at("holder","primary","grounds")
	await g.qa_at("counter","place","place_surface")
	await g.qa_at("holder","interact","pick")
	await g.qa_at("holder_socket","place","place_holder")
	await g.qa_at("jug","interact","pick")
	await g.qa_at("sink","primary","refill_jug")
	g.check(g.state.jug_water==1.,"jug refill from sink")
	await g.qa_direct("interact","faucet")
	await g.qa_at("counter","place","place_surface")
	g.check(not g.state.tap_on,"tap can close")
	g.save_game();g.restore_game()
	g.check(g.state.water==0. and g.state.jug_water==1. and g.state.grounds_in and g.state.filter_in and not g.state.tap_on,"repeat brew preparation persists")
	# Second complete brew, not merely the preparation. Holding the primary
	# action is the same continuous input contract as ordinary play.
	await g.qa_at("lid","interact","toggle_lid")
	await g.qa_at("jug","interact","pick")
	Input.action_press("primary")
	await g.qa_at("lid","primary","pour")
	Input.action_release("primary")
	await g.qa_at("counter","place","place_surface")
	await g.qa_at("lid","interact","toggle_lid")
	await g.qa_at("brewer","primary","brew")
	await create_timer(15.15).timeout
	g.check(g.state.brew_progress>=1. and g.state.coffee_level>.99,"second actual brew completes")
	await g.qa_at("mug","interact","pick")
	Input.action_press("primary")
	await g.qa_direct("primary","")
	Input.action_release("primary")
	g.check(g.state.sips==1 and not g.state.call_pending and g.state.events.count("call_started")==1,"coffee after dispatch cannot duplicate the call")
	print("OUTPOST_STAGE08_REPEAT_QA ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)
