extends RefCounted
## Legal licence notices shown in Settings -> Data -> Licences.
## Kept in English and never passed through translation.

const OTHER := """Villager voices (bibibobo)
Copyright (c) 2026 hakihakii (Lumoswitch), MIT License, source https://github.com/hakihakii/bibibobo

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE."""


## Longest piece one Label gets; longer text is cut at line ends.
const CHUNK := 2500


## The whole notice in reading order: the engine, what this game adapted, the engine's
## third-party components with their copyright lines, then the text of every licence they name.
static func sections() -> PackedStringArray:
	var out := PackedStringArray([
		"Godot Engine\n" + Engine.get_license_text().strip_edges(),
		OTHER,
		"Third-party components in Godot Engine:",
	])
	for entry: Dictionary in Engine.get_copyright_info():
		var lines := PackedStringArray([str(entry.get("name", "")).strip_edges()])
		for part: Dictionary in entry.get("parts", []):
			for owner: String in part.get("copyright", []):
				lines.append("Copyright " + owner)
			lines.append("Licence: " + str(part.get("license", "")).strip_edges())
		out.append("\n".join(lines))
	out.append("Licence texts")
	var texts := Engine.get_license_info()
	for licence: String in texts:
		out.append(licence + "\n" + str(texts[licence]).strip_edges())
	return out


static func text() -> String:
	return "\n\n".join(sections())


## The same text in pieces small enough to lay out a few per frame. Every piece is one Label.
static func chunks() -> PackedStringArray:
	var out := PackedStringArray()
	var piece := PackedStringArray()
	var length := 0
	for line: String in text().split("\n"):
		# Cut at an empty line where one is near, so the gap between labels looks like the rest.
		var full := length + line.length() > CHUNK
		if not piece.is_empty() and (full or (line.is_empty() and length > CHUNK / 2)):
			out.append("\n".join(piece))
			piece.clear()
			length = 0
		piece.append(line)
		length += line.length() + 1
	if not piece.is_empty():
		out.append("\n".join(piece))
	return out
