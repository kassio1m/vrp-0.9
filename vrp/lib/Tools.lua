local Tools = {}

-- ID Generator
function Tools.newIDGenerator()
	local r = setmetatable({},{ __index = Tools.IDGenerator })
	r:construct()
	return r
end

Tools.IDGenerator = {}

function Tools.IDGenerator:construct()
	self:clear()
end

function Tools.IDGenerator:clear()
	self.max = 0
	self.ids = {}
end

function Tools.IDGenerator:gen()
	if #self.ids > 0 then
		return table.remove(self.ids)
	else
		local r = self.max
		self.max = self.max + 1
		return r
	end
end

function Tools.IDGenerator:free(id)
	table.insert(self.ids, id)
end

return Tools