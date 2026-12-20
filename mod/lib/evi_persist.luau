--!strict
-- Chunked per-save persistence for enRAGE VI.
-- VISE's story-save blobs hold up to 4096 bytes under each of up to 16 names.
-- The world JSON is split across "enRAGE VI 1..N" with a small manifest at
-- "enRAGE VI" so larger worlds fit. The API is injected so it can be tested
-- with an in-memory map and wired to vise.gameui.save_get/save_set in game.

local Persist = {}

Persist.BASE_NAME = "enRAGE VI"
Persist.MAX_CHUNK_BYTES = 3500
Persist.MAX_CHUNKS = 15 -- plus manifest = 16 names, VISE's documented limit
Persist.MAGIC = "EVI1"

local function checksum(text: string): number
    local h = 5381
    for i = 1, #text do
        h = (h * 33 + string.byte(text, i)) % 4294967296
    end
    return h
end

function Persist.chunk_name(index: number): string
    return string.format("%s %d", Persist.BASE_NAME, index)
end

function Persist.split(text: string, chunk_size: number?): { string }
    local size = chunk_size or Persist.MAX_CHUNK_BYTES
    local chunks: { string } = {}
    local i = 1
    while i <= #text do
        chunks[#chunks + 1] = string.sub(text, i, i + size - 1)
        i += size
    end
    if #chunks == 0 then
        chunks[1] = ""
    end
    return chunks
end

-- api: { get = (name: string) -> (string?), set = (name: string, payload: string) -> (boolean, string?) }
function Persist.save(api: any, text: string): (boolean, string?)
    if type(text) ~= "string" then
        return false, "not_a_string"
    end
    local chunks = Persist.split(text, Persist.MAX_CHUNK_BYTES)
    if #chunks > Persist.MAX_CHUNKS then
        return false, "too_large"
    end
    local manifest = string.format("%s|%d|%d|%d", Persist.MAGIC, #chunks, #text, checksum(text))
    local ok, err = api.set(Persist.BASE_NAME, manifest)
    if not ok then
        return false, "manifest: " .. tostring(err or "write_failed")
    end
    for i, chunk in ipairs(chunks) do
        local wok, werr = api.set(Persist.chunk_name(i), chunk)
        if not wok then
            return false, string.format("chunk %d: %s", i, tostring(werr or "write_failed"))
        end
    end
    return true, nil
end

-- api.get(name) returns the payload string or nil.
function Persist.load(api: any): (string?, string?)
    local manifest = api.get(Persist.BASE_NAME)
    if manifest == nil then
        return nil, "empty"
    end
    if type(manifest) ~= "string" then
        return nil, "bad_manifest"
    end
    local magic, count_s, len_s, sum_s = string.match(manifest, "^([^|]+)|(%d+)|(%d+)|(%d+)$")
    if magic ~= Persist.MAGIC then
        return nil, "bad_manifest_magic"
    end
    local count = tonumber(count_s) or 0
    local total = tonumber(len_s) or -1
    local sum = tonumber(sum_s) or -1
    if count < 1 or count > Persist.MAX_CHUNKS then
        return nil, "bad_chunk_count"
    end
    local parts: { string } = {}
    for i = 1, count do
        local chunk = api.get(Persist.chunk_name(i))
        if type(chunk) ~= "string" then
            return nil, string.format("missing_chunk_%d", i)
        end
        parts[i] = chunk
    end
    local text = table.concat(parts)
    if #text ~= total then
        return nil, "length_mismatch"
    end
    if checksum(text) ~= sum then
        return nil, "checksum_mismatch"
    end
    return text, nil
end

function Persist.clear(api: any, previous_count: number?)
    api.set(Persist.BASE_NAME, nil)
    local n = previous_count or Persist.MAX_CHUNKS
    for i = 1, n do
        api.set(Persist.chunk_name(i), nil)
    end
end

return Persist
