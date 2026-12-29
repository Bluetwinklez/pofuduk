extends "res://tests/z_close_save.gd"

const Code := preload("res://scripts/save_code.gd")
const OLD := preload("res://tests/wardrobe.gd")
const FOUR := {"character":"cat","hat":"cap","face":"glasses","neck":"bowtie","back":"cape","hats":["cap"],"accs":["glasses","bowtie","cape"],"bank":137}
const FOUR_CODE := "PF1.139.eJxFy7EKg0AQRdF_efU0YhGYXxGLt8MkGwy6uAMpxH8PThG7e4tzwCp3WvgOhTEgqIzsBsGT5lC8PuzdOwSr2wJF2b7xdggK843tusro0CnxLKBZ7s3_LsF8-XWBDuPj_AHuzSs_.fea4c797ae55b0ae"

func exercise() -> void:
	var old: bool = OS.get_cmdline_user_args().has("r14")
	var fixture: String = OLD.OLD_SAVE if old else JSON.stringify(FOUR)
	var wallet: int = 97 if old else 137
	var outfit := {"head":"cap","face":"" if old else "glasses","neck":"" if old else "bowtie","back":"cape"}
	check(Game._write_checked(Game.SAVE_PATH, fixture), "write fixture")
	Game._load()
	verify(wallet, outfit, "disk")
	Game._save()
	Game.save = Game._fresh.duplicate(true)
	Game._load()
	verify(wallet, outfit, "reload")
	Game.save = Game._fresh.duplicate(true)
	check(Code.replace(Code.decode(OLD.OLD_CODE if old else FOUR_CODE)), "accept historical field layout")
	verify(wallet, outfit, "code")
	check(Code.restore() and Game.bank() == 0, "restore pre-import progress")

func verify(wallet: int, outfit: Dictionary, source: String) -> void:
	check(Game.bank() == wallet and Game.character_id() == "cat" and Game.worn() == outfit, source + " wallet, animal and outfit")
