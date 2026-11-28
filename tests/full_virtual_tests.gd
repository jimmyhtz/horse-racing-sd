extends SceneTree
const Session=preload("res://core/game_session.gd")
const V=preload("res://core/virtual_players.gd")
var failures:=0
func check(ok: bool, why: String) -> void:
	if not ok: failures+=1; printerr("FAIL: "+why)
func make_session():
	var s=Session.new(); s.fund_demo(); s.access.set_pin("operator","1234")
	return s
func _initialize() -> void:
	var s=make_session()
	if not s.has_method("apply_virtual_settings"):
		check(false,"full virtual account configuration is available"); quit(1); return
	var config=s.virtual_config.duplicate(true); config.account.temporary=false
	config.styles[0].appetite=1.0; config.styles[0].variation=0.0; config.styles[0].spread=1.0
	check(s.apply_virtual_settings(config),"enable full accounting")
	s.set_out(0); check(s.set_virtual_choice(1,1),"full virtual enters an unused seat")
	check(s.wager_total(1)==100 and s.available(1)==0,"full V cannot exceed its 100-credit bankroll")
	check(s.validate_state().is_empty(),"full V state reconciles before race")
	var restored=Session.new(); check(restored.restore(s.export_data()),"full V saved bets and account load")
	check(not restored.virtual_config.account.temporary and restored.players[1].balance==100,"full account mode persists")
	check(s.start_race(123) and s.players[1].balance==0,"full V stakes debit real credits")
	check(not s.apply_virtual_settings(config),"locked race rejects account changes")
	var interrupted=Session.new(); check(interrupted.restore(s.export_data()),"full V interrupted race recovers")
	check(interrupted.players[1].balance==100,"interrupted V stake refunded exactly once")
	var bets=s.players[1].bets.duplicate(); s.finish_race(s._race.run())
	var award: int=bets.get(s.current_result().pair,0)*s.board.payouts[s.current_result().pair]
	check(s.announce_result() and s.players[1].balance==award,"full V wins credited by ordinary settlement")
	check(not s.announce_result() and s.players[1].balance==award,"no duplicate award")
	check(s.validate_state().is_empty(),"settled V ledger reconciles")
	s.next_round(); var balance: int=s.players[1].balance
	check(s.set_virtual_choice(1,0) and s.players[1].balance==balance,"human takeover retains winnings")
	check(s.set_virtual_choice(1,1) and s.players[1].balance==balance,"reentering V grants no new credits")
	s.players[1].bets.clear(); check(s.adjust_balance(1,0,"set","1234"),"manager may adjust full V credits")
	check(s.players[1].state=="OUT" and s.wager_total(1)==0,"busted V sits out without blocking humans")
	check(not s.adjust_balance(1,50,"add","9999"),"manual V reload uses manager authorization")
	check(s.adjust_balance(1,50,"add","1234") and s.players[1].state=="READY","manual reload resumes V")
	check(s.players[1].balance==50 and s.wager_total(1)<=50,"reload adds balance and reserves affordable bets")
	var auto=make_session(); var options=auto.virtual_config.duplicate(true)
	options.account.temporary=false; options.account.auto_reload=true; options.account.reload_amount=30; options.account.reload_threshold=5
	auto.apply_virtual_settings(options); auto.adjust_balance(2,0,"set","1234"); auto.set_virtual_choice(2,1)
	check(auto.players[2].balance==30 and auto.players[2].state=="READY","automatic reload credits a busted V")
	for choice in range(2,13): auto.set_virtual_choice(2,choice)
	check(auto.players[2].balance==30,"style cycling cannot repeatedly reload")
	var resume=make_session(); var resumed=resume.virtual_config.duplicate(true); resumed.account.temporary=false
	resume.apply_virtual_settings(resumed); resume.adjust_balance(2,0,"set","1234"); resume.set_virtual_choice(2,1)
	resumed.account.auto_reload=true; resumed.account.reload_amount=40
	check(resume.apply_virtual_settings(resumed) and resume.players[2].balance==40 and resume.players[2].state=="READY","enabling automatic reload revives a currently busted V")
	resume.apply_virtual_settings(resumed)
	check(resume.players[2].balance==40,"reopening settings cannot reload twice")
	var protected=make_session(); protected.access.set_pin("player_0","4321"); protected.edit_bet(0,"1-2",3); protected.set_virtual_choice(0,1)
	var protected_config=protected.virtual_config.duplicate(true); protected_config.account.temporary=false
	check(protected.apply_virtual_settings(protected_config) and protected.virtual_choice(0)==0 and protected.players[0].bets=={"1-2":3},"VT conversion restores protected human wagers without authorizing new automatic bets")
	var pending=make_session(); pending.request_cash_out(0); pending.confirm_cash_out(0); pending.set_virtual_choice(0,1)
	var full=pending.virtual_config.duplicate(true); full.account.temporary=false
	check(not pending.apply_virtual_settings(full) and pending.players[0].pending==100,"pending cash-out blocks conversion without losing claim")
	var old=make_session().export_data(); old.schema=7; old.virtual_config.erase("account")
	var legacy=Session.new(); check(legacy.restore(old) and legacy.virtual_config.account.temporary,"old saves default to Temporary")
	var toggle=make_session(); toggle.edit_bet(0,"1-2",3); toggle.set_virtual_choice(0,1)
	var switch=toggle.virtual_config.duplicate(true); switch.account.temporary=false
	check(toggle.apply_virtual_settings(switch) and toggle.players[0].balance==100,"VT to V preserves credits")
	switch.account.temporary=true; check(toggle.apply_virtual_settings(switch),"V to VT creates protected state")
	check(toggle.validate_state().is_empty() and toggle.set_virtual_choice(0,0),"VT can restore human after conversion")
	print("Full virtual failures: ",failures); quit(1 if failures else 0)
