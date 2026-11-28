extends SceneTree
var failures:=0
func check(ok: bool, why: String):
	if not ok: failures+=1; printerr("FAIL: "+why)
func _initialize(): call_deferred("run")
func run():
	var app=load("res://ui/main.tscn").instantiate()
	app.save_path="user://full-v-panel-%d.json" % Time.get_ticks_usec()
	app.instance_guard.acquire(0); root.add_child(app); app.set_process(false)
	app.preferences.values.race_mute=true; app.preferences.values.house_mute=true
	app.session.access.credentials.clear(); app.session.access.set_pin("operator","1234")
	var config=app.session.virtual_config.duplicate(true); config.account.temporary=false
	app.session.apply_virtual_settings(config); app.preferences.values.virtual_temporary=false
	app.session.set_virtual_choice(1,1); app.select_player(1)
	await process_frame; await process_frame
	check(app.flow.screen=="virtual","full player selected")
	check(app.find_child("VirtualReload",true,false)!=null,"full player has normal Reload")
	check("CREDITS" in app.find_child("VirtualMini",true,false).get_child(0).text,"full player shows real credits")
	check(app.find_child("VirtualToggle1",true,false).text=="V 1","full player marked V")
	var original: int=app.session.players[1].balance
	var bets: Dictionary=app.session.players[1].bets.duplicate()
	app.find_child("VirtualManualPlay",true,false).pressed.emit()
	await process_frame; await process_frame
	check(app.flow.screen=="betting" and app.session.players[1].balance==original and app.session.players[1].bets==bets,"manual takeover preserves account and bets")
	app.cycle_virtual(1)
	await process_frame; await process_frame
	app.session.players[1].bets.clear(); check(app.session.adjust_balance(1,0,"set","1234"),"prepare busted full player")
	app.find_child("VirtualManualPlay",true,false).pressed.emit()
	await process_frame; await process_frame
	check(app.flow.screen=="inactive","busted manual seat shows reload")
	check(app.session.adjust_balance(1,60,"add","1234"),"manager reload accepted"); app.flow.after_reload(1); app.act(true)
	await process_frame; await process_frame
	check(app.flow.screen=="betting" and app.find_child("BetUp_1_2",true,false)!=null,"reload returns to working wager controls")
	app.open_settings("1234")
	await process_frame; await process_frame
	var panel=app.settings_panel
	for i in range(panel.navigation.item_count):
		if panel.navigation.get_item_text(i)=="Virtual Players": panel.navigate(i)
	await process_frame; await process_frame
	check(panel.find_child("VirtualTemporary",true,false)!=null,"renamed settings page has Temporary")
	check(panel.find_child("VirtualAccountOptions",true,false).is_visible_in_tree(),"full options visible in actual settings page")
	if DisplayServer.get_name()!="headless":
		RenderingServer.force_draw()
		panel.get_texture().get_image().save_png("user://virtual-settings.png")
		print("SETTINGS_IMAGE ",ProjectSettings.globalize_path("user://virtual-settings.png"))
	panel.return_to_game()
	await process_frame; await process_frame
	app.cycle_virtual(1)
	await process_frame; await process_frame
	if DisplayServer.get_name()!="headless":
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("user://full-virtual-player.png")
		print("PLAYER_IMAGE ",ProjectSettings.globalize_path("user://full-virtual-player.png"))
	app.session.access.set_pin("player_2","4321")
	app.cycle_virtual(2)
	await process_frame; await process_frame
	check(app.flow.active_player==2 and app.flow.screen=="pin" and app.find_child("PlayerPin",true,false)!=null,"other seat's full V request actually displays its PIN entry")
	app.submit_player_pin("4321")
	await process_frame; await process_frame
	check(app.flow.screen=="virtual" and app.session.virtual_choice(2)==1,"PIN entry opens full virtual console")
	var config_temp=app.session.virtual_config.duplicate(true); config_temp.account.temporary=true
	app.session.apply_virtual_settings(config_temp); app.preferences.values.virtual_temporary=true
	app.session.request_cash_out(3); app.session.confirm_cash_out(3); app.session.set_virtual_choice(3,1); app.select_player(3)
	await process_frame; await process_frame
	app.find_child("VirtualManualPlay",true,false).pressed.emit()
	await process_frame; await process_frame
	check(app.flow.screen=="overview" and app.session.players[3].state=="PENDING PAYOUT","pending human payout returns to overview when leaving VT")
	var mini=load("res://ui/mini_bets.gd").new(); root.add_child(mini)
	mini.configure({},40,7,2,false,true,"Tokens",false); mini.animate_credits(40,70,7,0)
	check(mini.get_child(0).text=="TOKENS 40","reload count-up preserves configured summary labels")
	mini.queue_free()
	app.queue_free(); await process_frame
	print("Full virtual panel failures: ",failures)
	quit(1 if failures else 0)
