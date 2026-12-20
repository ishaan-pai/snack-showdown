--!strict
--[[
	TruckNames
	The preset pool of food truck names plus a helper that deals out a
	duplicate-free set for one match.
]]

local TruckNames = {}

TruckNames.All = {
	"The Rolling Scone",
	"Wok This Way",
	"Grill or Be Grilled",
	"Nacho Average Truck",
	"Curry On My Wayward Bun",
	"Pita Pan",
	"Lord of the Fries",
	"Thai Me Up",
	"Hot Diggity Dog",
	"Franks A Lot",
	"Taco Bout Delicious",
	"The Codfather",
	"Pie Hard",
	"Waffle House Party",
	"Bun Voyage",
}

--[[
	Returns `count` distinct names picked at random from the pool.
	If `count` exceeds the pool size the pool is reused with a numeric
	suffix so callers always get exactly `count` entries.
]]
function TruckNames.pickUnique(count: number): { string }
	-- Copy so the shuffle never mutates the shared pool.
	local pool: { string } = table.clone(TruckNames.All)

	-- Fisher-Yates shuffle.
	for i = #pool, 2, -1 do
		local j = math.random(i)
		pool[i], pool[j] = pool[j], pool[i]
	end

	local picked: { string } = {}
	for i = 1, count do
		local name = pool[((i - 1) % #pool) + 1]
		if i > #pool then
			-- Pool exhausted: keep names unique with a suffix.
			name = `{name} #{math.ceil(i / #pool)}`
		end
		table.insert(picked, name)
	end

	return picked
end

return TruckNames
