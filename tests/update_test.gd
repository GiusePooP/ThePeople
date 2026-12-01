extends Node
## Prova l'aggiornamento automatico contro un server locale:
##   THEPEOPLE_UPDATE_API=http://127.0.0.1:8765/latest.json godot --headless --path . res://tests/update_test.tscn
func _ready():
	var u := Updater.new()
	add_child(u)
	u.check(true)
	for i in 300:
		await get_tree().create_timer(0.05).timeout
		if u._root.visible:
			break
	print("offerta: ", u._title.text)
	u._download()
	for i in 600:
		await get_tree().create_timer(0.05).timeout
		if u._title.text == "aggiornamento pronto" or u._title.text.begins_with("aggiornamento non"):
			break
	print("esito: ", u._title.text, " | ", u._body.text)
	var cfg := ConfigFile.new()
	cfg.load(Boot.INFO_PATH)
	print("installato: ", cfg.get_value("aggiornamento", "versione", "?"), " ", cfg.get_value("aggiornamento", "file", "?"))
	get_tree().quit()
