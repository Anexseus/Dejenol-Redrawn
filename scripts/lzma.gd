class_name Lzma
extends RefCounted
## LZMA1 decoder (raw stream: 5 bytes of properties and then data, without length), following the LZMA SDK's
## LzmaSpec. Used for the Mordor installers (SetupExtract). Can be run in pieces with run().

const PROB_INIT := 1024
const K_TOP := 1 << 24
const MASK := 0xFFFFFFFF
const MATCH_MIN := 2
const END_MARKER := 0xFFFFFFFF

var out_buf := PackedByteArray()
var out_pos := 0
var _src: PackedByteArray
var _ip := 0
var _range := 0
var _code := 0
var _lc := 3
var _lp := 0
var _pb := 2
var _dict := 0
var _lit := PackedInt32Array()
var _probs := PackedInt32Array()   # everything else (see offsets below)
var _state := 0
var _rep0 := 0
var _rep1 := 0
var _rep2 := 0
var _rep3 := 0
var _done := false
var _error := ""

# Offsets in _probs.
const IS_MATCH := 0                 # 12 << 4
const IS_REP := 192                 # 12
const IS_REP_G0 := 204
const IS_REP_G1 := 216
const IS_REP_G2 := 228
const IS_REP0_LONG := 240           # 12 << 4
const POS_SLOT := 432               # 4 * 64
const POS_DECODERS := 688           # 115 (1 + 114)
const ALIGN := 803                  # 16
const LEN := 819                    # len decoder: 2 + 16*8 + 16*8 + 256 = 514
const REP_LEN := 1333
const N_PROBS := 1847

var out: PackedByteArray:
	get:
		return out_buf.slice(0, out_pos)


func error() -> String:
	return _error


## Start on the stream `src` (the properties are the first 5 bytes).
func begin(src: PackedByteArray) -> void:
	_src = src
	var d := src[0]
	_lc = d % 9
	d = d / 9
	_lp = d % 5
	_pb = d / 5
	_dict = src[1] | (src[2] << 8) | (src[3] << 16) | (src[4] << 24)
	_ip = 5
	_lit.resize(0x300 << (_lc + _lp))
	_lit.fill(PROB_INIT)
	_probs.resize(N_PROBS)
	_probs.fill(PROB_INIT)
	out_buf.resize(1 << 20)
	out_pos = 0
	# The range decoder: the first byte must be 0.
	_range = MASK
	_code = 0
	if _src[_ip] != 0:
		_error = "bad stream"
		_done = true
	_ip += 1
	for i in 4:
		_code = (_code << 8) | _src[_ip]
		_ip += 1


func _byte() -> int:
	if _ip >= _src.size():
		_done = true
		return 0
	var b := _src[_ip]
	_ip += 1
	return b


func _bit(arr: PackedInt32Array, i: int) -> int:
	var p := arr[i]
	var bound := (_range >> 11) * p
	var r := 0
	if _code < bound:
		_range = bound
		arr[i] = p + ((2048 - p) >> 5)
	else:
		_range -= bound
		_code -= bound
		arr[i] = p - (p >> 5)
		r = 1
	if _range < K_TOP:
		_range = (_range << 8) & MASK
		_code = ((_code << 8) | _byte()) & MASK
	return r


func _direct(n: int) -> int:
	var res := 0
	for i in n:
		_range = _range >> 1
		var t := 1 if _code >= _range else 0
		if t == 1:
			_code -= _range
		res = (res << 1) | t
		if _range < K_TOP:
			_range = (_range << 8) & MASK
			_code = ((_code << 8) | _byte()) & MASK
	return res


func _tree(arr: PackedInt32Array, base: int, bits: int) -> int:
	var m := 1
	for i in bits:
		m = (m << 1) + _bit(arr, base + m)
	return m - (1 << bits)


func _tree_rev(arr: PackedInt32Array, base: int, bits: int) -> int:
	var m := 1
	var sym := 0
	for i in bits:
		var b := _bit(arr, base + m)
		m = (m << 1) + b
		sym |= b << i
	return sym


func _len(base: int, pos_state: int) -> int:
	# choice, choice2, low[16][8], mid[16][8], high[256]
	if _bit(_probs, base) == 0:
		return _tree(_probs, base + 2 + (pos_state << 3) - 1 + 1, 3)
	if _bit(_probs, base + 1) == 0:
		return 8 + _tree(_probs, base + 2 + 128 + (pos_state << 3) - 1 + 1, 3)
	return 16 + _tree(_probs, base + 2 + 256 - 1 + 1, 8)


func _put(b: int) -> void:
	if out_pos >= out_buf.size():
		out_buf.resize(out_buf.size() * 2)
	out_buf[out_pos] = b
	out_pos += 1


## Unpack until there are at least `target` bytes (or the stream ends). Returns true if there is more.
func run(target: int) -> bool:
	var pb_mask := (1 << _pb) - 1
	var lp_mask := (1 << _lp) - 1
	while out_pos < target and not _done:
		var pos_state := out_pos & pb_mask
		var s2 := (_state << 4) + pos_state
		if _bit(_probs, IS_MATCH + s2) == 0:
			# Literal.
			var prev := out_buf[out_pos - 1] if out_pos > 0 else 0
			var lit_state := ((out_pos & lp_mask) << _lc) + (prev >> (8 - _lc))
			var base := 0x300 * lit_state
			var sym := 1
			if _state >= 7:
				var mb := out_buf[out_pos - _rep0 - 1]
				while sym < 0x100:
					var mbit := (mb >> 7) & 1
					mb <<= 1
					var b := _bit(_lit, base + ((1 + mbit) << 8) + sym)
					sym = (sym << 1) | b
					if mbit != b:
						break
			while sym < 0x100:
				sym = (sym << 1) | _bit(_lit, base + sym)
			_put(sym - 0x100)
			_state = 0 if _state < 4 else (_state - 3 if _state < 10 else _state - 6)
			continue
		var length := 0
		if _bit(_probs, IS_REP + _state) != 0:
			if out_pos == 0:
				_error = "bad rep"
				_done = true
				break
			if _bit(_probs, IS_REP_G0 + _state) == 0:
				if _bit(_probs, IS_REP0_LONG + s2) == 0:
					# Short repeat: one byte.
					_state = 9 if _state < 7 else 11
					_put(out_buf[out_pos - _rep0 - 1])
					continue
			else:
				var dist := 0
				if _bit(_probs, IS_REP_G1 + _state) == 0:
					dist = _rep1
				else:
					if _bit(_probs, IS_REP_G2 + _state) == 0:
						dist = _rep2
					else:
						dist = _rep3
						_rep3 = _rep2
					_rep2 = _rep1
				_rep1 = _rep0
				_rep0 = dist
			length = _len(REP_LEN, pos_state)
			_state = 8 if _state < 7 else 11
		else:
			_rep3 = _rep2
			_rep2 = _rep1
			_rep1 = _rep0
			length = _len(LEN, pos_state)
			_state = 7 if _state < 7 else 10
			# Distance.
			var lstate := mini(length, 3)
			var slot := _tree(_probs, POS_SLOT + (lstate << 6), 6)
			var dist := slot
			if slot >= 4:
				var nbits := (slot >> 1) - 1
				dist = (2 | (slot & 1)) << nbits
				if slot < 14:
					dist += _tree_rev(_probs, POS_DECODERS + dist - slot, nbits)
				else:
					dist += _direct(nbits - 4) << 4
					dist += _tree_rev(_probs, ALIGN, 4)
				dist &= MASK
			_rep0 = dist
			if _rep0 == END_MARKER:
				_done = true
				break
			if _rep0 >= out_pos:
				_error = "bad distance"
				_done = true
				break
		length += MATCH_MIN
		var from := out_pos - _rep0 - 1
		if out_pos + length > out_buf.size():
			out_buf.resize(maxi(out_buf.size() * 2, out_pos + length + 16))
		for k in length:
			out_buf[out_pos] = out_buf[from + k]
			out_pos += 1
	return not _done
