extends RefCounted
## The player's pictures: the last MOST of them, as files in the app's own folder. Nothing is sent
## anywhere; in a browser the folder lies in the storage of the browser. Every picture has a small
## copy for the photo page, so that never more than one full picture is in memory.
## The pictures are no part of the save: "delete progress" leaves them, the photo page deletes them.

const MOST := 12
const Share := preload("res://scripts/share.gd")
const LONG_SIDE := 1600  ## a larger screen picture is made smaller, to save memory and room
const THUMB := Vector2i(240, 135)
const QUALITY := 0.92

## Tests have a folder of their own.
static var folder := "user://photos_test/" if Game._is_test_run() else "user://photos/"


## The numbers of all pictures, the newest first.
static func list() -> Array[int]:
	var found: Array[int] = []
	var here := DirAccess.open(folder)
	if here == null:
		return found
	for file in here.get_files():
		var number := file.trim_prefix("photo_").trim_suffix(".jpg")
		if file == "photo_%s.jpg" % number and number.is_valid_int() and int(number) > 0:
			found.append(int(number))
	found.sort()
	found.reverse()
	return found


static func path_of(number: int) -> String:
	return folder + "photo_%d.jpg" % number


static func thumb_path_of(number: int) -> String:
	return folder + "small_%d.jpg" % number


## Keeps a picture and forgets the oldest ones above MOST. Returns its number, 0 when there was no
## room. `image` is made smaller in place.
static func keep(image: Image) -> int:
	if image == null or image.is_empty():
		return 0
	DirAccess.make_dir_recursive_absolute(folder)
	fit(image)
	var all := list()
	var number: int = 1 if all.is_empty() else all[0] + 1
	if image.save_jpg(path_of(number), QUALITY) != OK:
		DirAccess.remove_absolute(path_of(number))
		return 0
	_small(image).save_jpg(thumb_path_of(number), 0.85)
	all.push_front(number)
	for old: int in all.slice(MOST):
		forget(old)
	return number


static func fit(image: Image) -> void:
	if image.get_format() != Image.FORMAT_RGB8:
		image.convert(Image.FORMAT_RGB8)
	var longest := maxi(image.get_width(), image.get_height())
	if longest > LONG_SIDE:
		var share := float(LONG_SIDE) / longest
		image.resize(maxi(roundi(image.get_width() * share), 1), maxi(roundi(image.get_height() * share), 1), Image.INTERPOLATE_BILINEAR)


## The middle of the picture in the shape of a thumbnail.
static func _small(image: Image) -> Image:
	var size := Vector2(image.get_size())
	var cut := Vector2(THUMB) * minf(size.x / THUMB.x, size.y / THUMB.y)
	var small := image.get_region(Rect2i(Vector2i((size - cut) * 0.5), Vector2i(cut).max(Vector2i.ONE)))
	small.resize(THUMB.x, THUMB.y, Image.INTERPOLATE_BILINEAR)
	return small


## The full picture, or null when the file is gone or damaged.
static func picture(number: int) -> Image:
	return _read(path_of(number))


## The small copy. When it is missing it is made again.
static func thumb(number: int) -> Image:
	var small := _read(thumb_path_of(number))
	if small == null:
		var full := picture(number)
		if full:
			small = _small(full)
			small.save_jpg(thumb_path_of(number), 0.85)
	return small


static func _read(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	# Looked at first: the reader prints an error for anything that is no picture.
	if bytes.size() < 100 or bytes[0] != 0xFF or bytes[1] != 0xD8 or bytes[-2] != 0xFF or bytes[-1] != 0xD9:
		return null
	var image := Image.new()
	return image if image.load_jpg_from_buffer(bytes) == OK and not image.is_empty() else null


static func forget(number: int) -> void:
	for path: String in [path_of(number), thumb_path_of(number)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


# --- Out of the game ---

## A browser can hand a picture over; the phone app only where the share plugin is built in (share.gd).
static func can_share() -> bool:
	return OS.has_feature("web") or Share.available()


## In a browser the share sheet on a phone or tablet, otherwise a download; in the app the plugin's
## sheet. Call it from a press of a button.
static func share(number: int) -> void:
	if not OS.has_feature("web"):
		Share.image(path_of(number))
		return
	var image := picture(number)
	if image == null:
		return
	var bytes := image.save_png_to_buffer()
	image = null
	var file := "pofuduk_%d.png" % number
	var shared: Variant = JavaScriptBridge.eval(share_code(bytes, file), true)
	if shared != true:
		JavaScriptBridge.download_buffer(bytes, file, "image/png")


## True when the share sheet opens. If the browser then refuses, the page downloads the file itself.
static func share_code(bytes: PackedByteArray, file: String) -> String:
	return "(function(b,n){try{if(!navigator.maxTouchPoints||!navigator.canShare)return false;" \
		+ "var s=atob(b),a=new Uint8Array(s.length);for(var i=0;i<s.length;i++)a[i]=s.charCodeAt(i);" \
		+ "var f=new File([a],n,{type:'image/png'});if(!navigator.canShare({files:[f]}))return false;" \
		+ "navigator.share({files:[f]}).catch(function(e){if(e&&e.name==='AbortError')return;" \
		+ "var u=URL.createObjectURL(f),l=document.createElement('a');l.href=u;l.download=n;" \
		+ "document.body.appendChild(l);l.click();l.remove();setTimeout(function(){URL.revokeObjectURL(u)},9000)});" \
		+ "return true}catch(e){return false}})('%s','%s')" % [Marshalls.raw_to_base64(bytes), file]


## Where the pictures are, in plain words.
static func where_text() -> String:
	if OS.has_feature("web"):
		return "Fotoğrafların bu tarayıcıda, oyunun içinde durur. Dışarı almak için Paylaş'a bas."
	return "Fotoğrafların oyunun içinde durur. Dışarı almak için Paylaş'a bas." if can_share() \
			else "Fotoğrafların oyunun içinde durur, telefonun galerisinde görünmez."
