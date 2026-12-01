extends Node
## Primo autoload, senza dipendenze: prima che il motore carichi qualunque
## altro script o risorsa, monta l'ultimo aggiornamento scaricato (un file .pck
## in user://aggiornamenti) se è più recente della versione installata.
##
## Nota: un aggiornamento .pck sostituisce script, scene e risorse, ma non
## project.godot (autoload, impostazioni del motore) né il motore stesso.
## Per quei cambiamenti serve riscaricare il gioco completo.

const UPDATE_DIR := "user://aggiornamenti"
const INFO_PATH := "user://aggiornamenti/installato.cfg"

var base_version: String = "0.0.0"
var patch_version: String = ""


func _init() -> void:
	base_version = str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	if OS.has_feature("editor"):
		return
	var cfg := ConfigFile.new()
	if cfg.load(INFO_PATH) != OK:
		return
	var v := str(cfg.get_value("aggiornamento", "versione", ""))
	var file := str(cfg.get_value("aggiornamento", "file", ""))
	if v == "" or not FileAccess.file_exists(file) or compare(v, base_version) <= 0:
		return
	if ProjectSettings.load_resource_pack(file, true):
		patch_version = v
		print("The People: aggiornamento %s caricato" % v)


## Versione effettivamente in uso (gioco base o aggiornamento).
func current_version() -> String:
	return patch_version if patch_version != "" else base_version


## Confronta due versioni "1.2.3" (anche con "v" davanti): -1, 0 o 1.
static func compare(a: String, b: String) -> int:
	var pa := a.trim_prefix("v").split(".")
	var pb := b.trim_prefix("v").split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0
