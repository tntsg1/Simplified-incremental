extends Node
# General settings contain no weapons. Missile options belong to the clicked silo.
var game: Control

func setup(owner_game: Control) -> void:
	game=owner_game

func open_pause_root() -> void:
	preload("res://scripts/feedback/feedback_hub.gd").grab_frame()   # (TODO 491: the feedback's picture is the game, not this menu)
	game.close_body_card()
	game.menu="city_pause"
	game.freeze_soon()
	game.sim.manual_held=false; game.sim.manual_queued=false
	# The pause panel rises out of the defense core like a hologram.
	game.modal_origin=game.field_core_screen()
	var column: VBoxContainer=game.new_modal(minf(640,game.size.x-64),game.words("暂停","Paused"),game.words("战斗及计时已暂停","Battle and timers paused"))
	column.add_theme_constant_override("separation",10)
	column.add_child(game.button(game.words("继续游戏","Continue"),game.close_modal,true))
	column.add_child(game.button(game.words("防御配置","Defense Settings"),func():game.open_pause(true)))
	column.add_child(preload("res://scripts/feedback/feedback_hub.gd").badge(game.button(game.words("反馈  [F8]","Feedback  [F8]"),func():preload("res://scripts/feedback/feedback_hub.gd").open_from_menu())))   # (TODO 491: a gold dot while a reply waits)
	var leave: Button=game.button(game.words("返回主菜单","Main Menu"),game.save_and_exit_to_title)
	leave.tooltip_text=game.words("保存进度并回到主菜单","Save progress and return to the main menu")
	column.add_child(leave)
	if OS.is_debug_build() and game.dev_mode:
		var grid:=GridContainer.new()
		grid.columns=2
		grid.add_theme_constant_override("h_separation",8)
		grid.add_theme_constant_override("v_separation",8)
		column.add_child(grid)
		for entry in [[game.words("资金 ×10","Funds ×10"),game.dev_money],[game.words("上一波","Previous wave"),game.dev_prev_wave],[game.words("跳过本波","Skip wave"),game.dev_skip_wave],[game.words("击毁 Boss","Destroy Boss"),game.dev_kill_boss],[game.words("上一章","Previous chapter"),game.dev_prev_stage],[game.words("直达下一章","Next chapter"),game.dev_next_stage],[game.dev_god_button.text,game.dev_toggle_god],[game.dev_ult_button.text,game.dev_toggle_ult],[game.dev_ult_kind_button.text,game.dev_cycle_ult_kind]]:
			var action: Callable=entry[1]
			var choice: Button=game.button(entry[0],func():action.call(); game.close_modal())
			choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			grid.add_child(choice)

func refresh() -> void:
	pass

func open_silo() -> void:
	if game.sim.stage==0: game.open_silo_card()
