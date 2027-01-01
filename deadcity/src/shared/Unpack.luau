--!strict
-- Reads the text-packed meshes and pictures that travel inside the place. Works in short slices so no frame is held up.
local Unpack = {}

local decode = buffer.create(256)
for i = 0, 63 do
	buffer.writeu8(decode, ("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"):byte(i + 1), i)
end

function Unpack.breathe(since: number): number -- gives the frame back every few milliseconds
	if os.clock() - since > 0.006 then
		task.wait()
		return os.clock()
	end
	return since
end

function Unpack.bytes(text: string): buffer
	local source = buffer.fromstring(text)
	local count = #text // 4
	local pad = if text:sub(-2) == "==" then 2 elseif text:sub(-1) == "=" then 1 else 0
	local out = buffer.create(count * 3)
	local since = os.clock()
	for i = 0, count - 1 do
		local word = buffer.readu32(source, i * 4)
		local value = bit32.lshift(buffer.readu8(decode, bit32.band(word, 255)), 18)
			+ bit32.lshift(buffer.readu8(decode, bit32.band(bit32.rshift(word, 8), 255)), 12)
			+ bit32.lshift(buffer.readu8(decode, bit32.band(bit32.rshift(word, 16), 255)), 6)
			+ buffer.readu8(decode, bit32.rshift(word, 24))
		buffer.writeu8(out, i * 3, bit32.rshift(value, 16))
		buffer.writeu8(out, i * 3 + 1, bit32.band(bit32.rshift(value, 8), 255))
		buffer.writeu8(out, i * 3 + 2, bit32.band(value, 255))
		if i % 2048 == 0 then
			since = Unpack.breathe(since)
		end
	end
	local result = buffer.create(count * 3 - pad)
	buffer.copy(result, 0, out, 0, count * 3 - pad)
	return result
end

-- 200 colours of three bytes each -> ready-to-write pixels
function Unpack.palette(data: buffer): { number }
	local palette = table.create(200)
	for i = 0, 199 do
		palette[i + 1] = 0xff000000 + buffer.readu8(data, i * 3 + 2) * 65536 + buffer.readu8(data, i * 3 + 1) * 256 + buffer.readu8(data, i * 3)
	end
	return palette
end

function Unpack.pixels(data: buffer, from: number, count: number, palette: { number }): buffer
	local pixels = buffer.create(count * 4)
	local since = os.clock()
	for i = 0, count - 1 do
		buffer.writeu32(pixels, i * 4, palette[buffer.readu8(data, from + i) + 1])
		if i % 4096 == 0 then
			since = Unpack.breathe(since)
		end
	end
	return pixels
end

return Unpack
