extends VBoxContainer
const V = preload("res://core/virtual_players.gd")
var flow: RefCounted
var seat_index := 0
var controls: VBoxContainer
var account_options: VBoxContainer
var temporary: CheckButton
var account_controls := {}
func configure(controller: RefCounted) -> void:
	flow=controller
	var title := Label.new()
	title.text="Virtual Players"
	add_child(title)
	var note := Label.new()
	note.text="Temporary players (VT) leave human credits untouched. Turn Temporary off for full players (V) that spend credits and keep winnings. Choose styles on the betting panels. Random styles remain hidden."
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(note)
	temporary=CheckButton.new(); temporary.name="VirtualTemporary"; temporary.text="Temporary"
	temporary.button_pressed=flow.preferences.values.virtual_temporary
	temporary.set_meta("help_context","virtual_temporary")
	add_child(temporary)
	account_options=VBoxContainer.new(); account_options.name="VirtualAccountOptions"
	add_child(account_options)
	for item in [["virtual_starting_credits","Starting credits (new games)",0],["virtual_rebuy","Automatic reload",0],["virtual_reload_threshold","Reload at or below credits",0],["virtual_rebuy_amount","Reload amount",1]]:
		var row:=HBoxContainer.new(); account_options.add_child(row)
		var label:=Label.new(); label.text=item[1]; label.custom_minimum_size.x=235; row.add_child(label)
		var key: String=item[0]
		var control: Control
		if key=="virtual_rebuy":
			var toggle:=CheckButton.new(); toggle.button_pressed=flow.preferences.values[key]
			toggle.toggled.connect(func(value): flow.preferences.set_value(key,value))
			control=toggle
		else:
			var amount:=SpinBox.new(); amount.min_value=item[2]; amount.max_value=10000; amount.step=1
			amount.value=flow.preferences.values[key]
			amount.value_changed.connect(func(value): flow.preferences.set_value(key,int(value)))
			control=amount
		control.name="VirtualAccount_"+key; control.set_meta("help_context",key)
		row.add_child(control); account_controls[key]=control
	var explanation:=Label.new()
	explanation.text="Existing players keep their balance. Starting credits apply to new games. Without automatic reload, a busted player waits for the manager's normal Reload action."
	explanation.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	account_options.add_child(explanation)
	temporary.toggled.connect(func(value): flow.preferences.set_value("virtual_temporary",value); account_options.visible=not value)
	refresh_account()
	var player := OptionButton.new()
	for i in range(8): player.add_item("Player %d" % (i+1))
	player.item_selected.connect(func(index): seat_index=index; rebuild())
	add_child(player)
	controls=VBoxContainer.new(); add_child(controls)
	rebuild()
	visibility_changed.connect(func(): if visible and controls!=null: refresh_account(); rebuild())

func refresh_account() -> void:
	temporary.set_pressed_no_signal(flow.preferences.values.virtual_temporary)
	account_options.visible=not temporary.button_pressed
	for key in account_controls:
		if account_controls[key] is CheckButton: account_controls[key].set_pressed_no_signal(flow.preferences.values[key])
		else: account_controls[key].set_value_no_signal(flow.preferences.values[key])

func rebuild() -> void:
	for child in controls.get_children(): controls.remove_child(child); child.queue_free()
	var seat: Dictionary=flow.virtual_draft.seats[seat_index]
	var mode := OptionButton.new()
	mode.name="VirtualStyleMode"
	for value in V.MODES: mode.add_item(value)
	mode.select(V.MODES.find(seat.mode))
	mode.disabled=true
	mode.tooltip_text="Change mode using V on the betting panels."
	controls.add_child(mode)
	var preset := OptionButton.new()
	preset.name="VirtualPreset"
	for i in range(10): preset.add_item("Style %d" % (i+1))
	preset.select(seat.preset)
	preset.disabled=seat.mode!=V.MODES[0]
	preset.item_selected.connect(func(index): seat.preset=index; rebuild())
	controls.add_child(preset)
	var random_mode: bool=seat.mode!=V.MODES[0]
	if random_mode:
		var hidden := Label.new()
		hidden.text="Hidden personality. Sliders are inactive and show no selected values."
		hidden.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		controls.add_child(hidden)
	var style: Dictionary=flow.virtual_draft.styles[seat.preset]
	for factor in V.FACTORS:
		var row := HBoxContainer.new()
		var label := Label.new(); label.text=factor[1]; label.custom_minimum_size.x=235
		row.add_child(label)
		var slider := HSlider.new()
		slider.name="VirtualFactor_"+factor[0]
		slider.min_value=factor[2]; slider.max_value=factor[3]; slider.step=factor[4]
		slider.value=(float(factor[2])+float(factor[3]))/2.0 if random_mode else style[factor[0]]
		slider.editable=not random_mode
		slider.size_flags_horizontal=SIZE_EXPAND_FILL
		slider.custom_minimum_size.x=150
		row.add_child(slider)
		var value := Label.new(); value.custom_minimum_size.x=60
		value.text="Hidden" if random_mode else readable(slider.value,float(factor[3]))
		row.add_child(value)
		slider.value_changed.connect(func(amount): style[factor[0]]=amount; value.text=readable(amount,float(factor[3])))
		if random_mode: row.modulate=Color(1,1,1,0.45)
		controls.add_child(row)
	var reset := Button.new()
	reset.text="Return Style %d to defaults" % (seat.preset+1)
	reset.disabled=random_mode
	reset.pressed.connect(func(): flow.virtual_draft.styles[seat.preset]=V.default_styles()[seat.preset]; rebuild())
	controls.add_child(reset)

func readable(value: float, maximum: float) -> String:
	return "%d%%" % roundi(value*100.0) if maximum==1.0 else str(roundi(value))
