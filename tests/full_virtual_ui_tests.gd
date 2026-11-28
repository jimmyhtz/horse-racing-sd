extends SceneTree
var failures:=0
func check(ok: bool, why: String):
	if not ok: failures+=1; printerr("FAIL: "+why)
func _initialize(): call_deferred("run")
func run():
	var s=load("res://core/game_session.gd").new(); s.fund_demo(); s.access.set_pin("operator","1234")
	var prefs=load("res://core/game_settings.gd").new()
	if not prefs.values.has("virtual_temporary"):
		check(false,"Virtual Players Temporary preference exists"); quit(1); return
	var flow=load("res://core/player_flow.gd").new(s,prefs)
	flow.begin_settings("1234")
	var editor=load("res://ui/virtual_settings.gd").new(); root.add_child(editor); editor.configure(flow)
	var toggle=editor.find_child("VirtualTemporary",true,false)
	check(toggle!=null and toggle.button_pressed,"Temporary defaults on")
	check(not editor.find_child("VirtualAccountOptions",true,false).visible,"full account controls hidden in Temporary")
	toggle.button_pressed=false
	check(editor.find_child("VirtualAccountOptions",true,false).visible,"turning Temporary off reveals account options")
	prefs.values.virtual_starting_credits=250
	prefs.save_profile("Full players")
	check(flow.finish_settings() and not s.virtual_config.account.temporary,"return applies full accounts")
	s.set_virtual_choice(1,1)
	var fresh=load("res://core/new_game.gd").from_current(s,prefs)
	check(fresh.ok and fresh.session.players[1].balance==250,"new full V starts at configured amount")
	check(fresh.ok and fresh.session.players[0].balance==100,"new human keeps ordinary starting credits")
	prefs.values.virtual_temporary=true; prefs.load_profile("Full players")
	check(not prefs.values.virtual_temporary,"profile restores virtual-account selection")
	s.set_virtual_choice(1,0); s.players[1].bets.clear(); s.adjust_balance(1,0,"set","1234")
	flow.select_player(1); check(flow.screen=="inactive","busted human opens reload panel")
	if not flow.has_method("after_reload"):
		check(false,"reload return flow exists")
	else:
		s.adjust_balance(1,50,"add","1234"); flow.after_reload(1)
		check(flow.screen=="betting" and flow.active_player==1,"reload returns same human to editable betting")
		s.access.set_pin("player_1","4321"); flow.screen="inactive"; flow.after_reload(1)
		check(flow.screen=="pin","reload return respects existing player PIN")
		flow.screen="overview"; flow.after_reload(0)
		check(flow.screen=="overview","reloading another player leaves current flow intact")
	flow.select_player(0)
	check(flow.cycle_virtual(1) and flow.screen=="pin" and s.virtual_choice(1)==0,"full automatic bets respect another player's PIN")
	check(not flow.enter_pin("1111") and s.virtual_choice(1)==0,"incorrect PIN cannot spend full-player credits")
	check(flow.enter_pin("4321") and flow.screen=="virtual" and s.virtual_choice(1)==1,"correct PIN authorizes automatic betting")
	check(flow.cycle_virtual(1) and s.virtual_choice(1)==2,"unlocked player can select another style")
	var store=load("res://core/session_store.gd").new()
	prefs.values.virtual_temporary=true; prefs.save_profile("Temporary draft")
	var path="user://virtual-draft-%d.json" % Time.get_ticks_usec()
	check(store.save(s,prefs,path),"autosave during draft edit")
	var loaded=store.load_session(path)
	check(loaded.ok and not loaded.settings.values.virtual_temporary and not loaded.session.virtual_config.account.temporary,"restart restores consistent active accounting")
	check(loaded.ok and loaded.settings.profiles["Temporary draft"].virtual_temporary,"explicit profile retains draft separately")
	var seat_game=load("res://core/game_session.gd").new(); seat_game.fund_demo()
	var seat_prefs=load("res://core/game_settings.gd").new()
	var seat_flow=load("res://core/player_flow.gd").new(seat_game,seat_prefs)
	seat_game.set_virtual_choice(0,1); seat_flow.select_player(0); seat_flow.begin_settings()
	seat_flow.drafts[0].pin="2468"; seat_flow.drafts[0].confirm="2468"; seat_prefs.values.virtual_temporary=false
	check(seat_flow.finish_settings() and seat_game.virtual_choice(0)==0 and seat_flow.screen=="pin","new PIN and full conversion in one visit require player authorization")
	seat_flow.enter_pin("2468"); seat_flow.begin_settings(); seat_flow.drafts[0].pin="1357"; seat_flow.drafts[0].confirm="1357"
	check(seat_flow.finish_settings() and seat_flow.screen=="pin","changing PIN invalidates open manual console")
	seat_flow.cycle_virtual(0)
	check(seat_game.virtual_choice(0)==0 and not seat_flow.enter_pin("2468"),"old PIN cannot enable full V")
	check(seat_flow.enter_pin("1357") and seat_game.virtual_choice(0)==1,"new PIN can enable full V")
	editor.queue_free()
	await process_frame
	print("Full virtual UI failures: ",failures); quit(1 if failures else 0)
