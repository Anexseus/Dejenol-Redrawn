class_name HelpText
## Texts from the player's own Mordor help (MORDOR.hhc + the html folder in the Mordor folder).
## Used for short descriptions of guilds and races. If the help is not found, "" is returned.

static var _pages := {}
static var _toc := {}


## The section right below the heading `heading` on the help page `topic` (for example "Races", "Human").
static func section(topic: String, heading: String) -> String:
	var lines := _page(topic)
	for i in lines.size():
		if String(lines[i]) == heading:
			for j in range(i + 1, mini(i + 4, lines.size())):
				var t := String(lines[j])
				if t.length() > 40:
					return t
			return ""
	return ""


static func _root() -> String:
	var src := String(DB.data_root())
	if src == "":
		src = "C:/MORDOR"
	return src


static func _page(topic: String) -> Array:
	if _pages.has(topic):
		return _pages[topic]
	var lines := []
	var file := _toc_lookup(topic)
	if file != "":
		var path := _root().path_join(file)
		if FileAccess.file_exists(path):
			lines = _strip(FileAccess.get_file_as_bytes(path))
	_pages[topic] = lines
	return lines


static func _toc_lookup(topic: String) -> String:
	if _toc.is_empty():
		var hhc := _root().path_join("MORDOR.hhc")
		if not FileAccess.file_exists(hhc):
			return ""
		var s := _text(FileAccess.get_file_as_bytes(hhc))
		var re := RegEx.new()
		re.compile('(?i)name="Name"\\s+value="([^"]+)">\\s*<param\\s+name="Local"\\s+value="([^"]+)"')
		for m in re.search_all(s):
			_toc[_unescape(m.get_string(1))] = m.get_string(2)
	return String(_toc.get(topic, ""))


static func _text(b: PackedByteArray) -> String:
	var s := b.get_string_from_utf8()
	if s == "" and not b.is_empty():
		s = b.get_string_from_ascii()
	return s


static func _strip(b: PackedByteArray) -> Array:
	var s := _text(b)
	var re := RegEx.new()
	re.compile("(?is)<(script|style)[^>]*>.*?</\\1>")
	s = re.sub(s, "", true)
	re.compile("(?i)<br\\s*/?>|</p>|</tr>|</h\\d>|</div>")
	s = re.sub(s, "\n", true)
	re.compile("<[^>]+>")
	s = re.sub(s, "", true)
	s = _unescape(s)
	var out := []
	for l in s.split("\n"):
		var t := String(l).strip_edges()
		while t.contains("  "):
			t = t.replace("  ", " ")
		if t != "":
			out.append(t)
	return out


static func _unescape(s: String) -> String:
	return s.replace("&nbsp;", " ").replace("&quot;", "\"").replace("&#39;", "'").replace("&lt;", "<") \
		.replace("&gt;", ">").replace("&amp;", "&")
