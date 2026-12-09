zb = zb or {}

if (CLIENT) then
    local entityMeta = FindMetaTable("Entity")
    local playerMeta = FindMetaTable("Player")

    zb.net = zb.net or {}
    zb.net.globals = zb.net.globals or {}

    net.Receive("zbGlobalVarSet", function()
        local key, var = net.ReadString(), net.ReadType()

    	zb.net.globals[key] = var

        hook.Run("OnGlobalVarSet", key, var)
    end)

    net.Receive("zbNetVarSet", function()
        local index = net.ReadUInt(16)

		local key = net.ReadString()
    	local var = net.ReadType()
		
        zb.net[index] = zb.net[index] or {}
        zb.net[index][key] = var

		-- print(index, key)
		
		if IsValid(Entity(index)) then
			hook.Run("OnNetVarSet", index, key, var)
		else
			zb.net[index].waiting = true
		end
    end)
	
    net.Receive("zbNetVarDelete", function()
    	zb.net[net.ReadUInt(16)] = nil
    end)

    net.Receive("zbLocalVarSet", function()
    	local key = net.ReadString()
    	local var = net.ReadType()

    	zb.net[LocalPlayer():EntIndex()] = zb.net[LocalPlayer():EntIndex()] or {}
    	zb.net[LocalPlayer():EntIndex()][key] = var

    	hook.Run("OnLocalVarSet", key, var)
    end)

    function GetNetVar(key, default) -- luacheck: globals GetNetVar
    	local value = zb.net.globals[key]

    	return value != nil and value or default
    end

    function entityMeta:GetNetVar(key, default)
    	local index = self:EntIndex()

    	if (zb.net[index] and zb.net[index][key] != nil) then
    		return zb.net[index][key]
    	end

    	return default
    end

    playerMeta.GetLocalVar = entityMeta.GetNetVar

	hook.Add("InitPostEntity", "OnRequestFullUpdate_zb", function()
		LocalPlayer():SyncVars()
	end)

	function playerMeta:SyncVars()
		net.Start("ZB_request_fullupdate")
		net.SendToServer()
	end
else
	util.AddNetworkString("ZB_request_fullupdate")

	net.Receive("ZB_request_fullupdate",function(len,ply)
		ply.cooldown_sendnet = ply.cooldown_sendnet or 0
		if ply.cooldown_sendnet < CurTime() then
			ply.cooldown_sendnet = CurTime() + 1

			ply:SyncVars()
		end
	end)

	gameevent.Listen( "OnRequestFullUpdate" )
	hook.Add("OnRequestFullUpdate", "OnRequestFullUpdate_zb", function(data)
		local ply = Player(data.userid)
		if IsValid(ply) then ply:SyncVars() end
	end)
	
	
    local entityMeta = FindMetaTable("Entity")
    local playerMeta = FindMetaTable("Player")

    zb.net = zb.net or {}
    zb.net.list = zb.net.list or {}
    zb.net.locals = zb.net.locals or {}
    zb.net.globals = zb.net.globals or {}

    util.AddNetworkString("zbGlobalVarSet")
    util.AddNetworkString("zbLocalVarSet")
    util.AddNetworkString("zbNetVarSet")
    util.AddNetworkString("zbNetVarDelete")

    local function CheckBadType(name, object)
		return false
    	--[[if (isfunction(object)) then
    		ErrorNoHalt("Net var '" .. name .. "' contains a bad object type!")

    		return true
    	elseif (istable(object)) then
    		for k, v in pairs(object) do
    			if (CheckBadType(name, k) or CheckBadType(name, v)) then
    				return true
    			end
    		end
    	end--]]
    end

    -- Chudmorse: values that did not change are not broadcast again.
    -- Only plain values. Tables are edited in place by other code, and an entity may be sent again on purpose
    -- because a client did not know it yet, so both always go out.
    local NOTHING = {}
    local sentVars, sentGlobals = {}, {}

    local function Token(value)
    	if value == nil then return NOTHING end
    	if isnumber(value) or isstring(value) or isbool(value) then return value end
    	if isvector(value) then return "v" .. value.x .. " " .. value.y .. " " .. value.z end
    	if isangle(value) then return "a" .. value.p .. " " .. value.y .. " " .. value.r end
    end

    function GetNetVar(key, default)
    	local value = zb.net.globals[key]

    	return value != nil and value or default
    end

    function SetNetVar(key, value, receiver, unreliable)
    	if (CheckBadType(key, value)) then return end

    	zb.net.globals[key] = value

    	local token
    	if receiver == nil and not unreliable then token = Token(value) end
    	if token ~= nil and sentGlobals[key] == token then return end
    	sentGlobals[key] = token

    	net.Start("zbGlobalVarSet", unreliable)
    	net.WriteString(key)
    	net.WriteType(value)

    	if (receiver == nil) then
    		net.Broadcast()
    	else
    		net.Send(receiver)
    	end
    end
	
    function playerMeta:SyncVars()
    	for k, v in pairs(zb.net.globals) do
    		net.Start("zbGlobalVarSet")
    			net.WriteString(k)
    			net.WriteType(v)
    		net.Send(self)
    	end

    	for k, v in pairs(zb.net.locals[self] or {}) do
    		net.Start("zbLocalVarSet")
    			net.WriteString(k)
    			net.WriteType(v)
    		net.Send(self)
    	end

    	-- Chudmorse: everything about every entity used to go out in one tick, which choked the connection of whoever
    	-- was joining and stalled the server. Now it is spread out, players first.
    	local queue, rest = {}, {}
    	for entity, data in pairs(zb.net.list) do
    		if (IsValid(entity)) then
    			local to = entity:IsPlayer() and queue or rest
    			for k in pairs(data) do to[#to + 1] = {entity, k} end
			else
				zb.net.list[entity] = nil
    		end
    	end
    	for i = 1, #rest do queue[#queue + 1] = rest[i] end
    	zb.net.syncing[self] = {list = queue, at = 1}
    end

    zb.net.syncing = zb.net.syncing or {}
    local SYNC_MESSAGES, SYNC_BYTES = 40, 12000 -- per player and tick

    hook.Add("Tick", "ZB_SyncVars", function()
    	for ply, q in pairs(zb.net.syncing) do
    		if not IsValid(ply) then
    			zb.net.syncing[ply] = nil
    		else
    			local count, bytes = 0, 0
    			while count < SYNC_MESSAGES and bytes < SYNC_BYTES do
    				local item = q.list[q.at]
    				if not item then zb.net.syncing[ply] = nil break end
    				q.at = q.at + 1
    				local entity, key = item[1], item[2]
    				local data = IsValid(entity) and zb.net.list[entity]
    				if data and data[key] ~= nil then -- the value as it is now
    					net.Start("zbNetVarSet")
    						net.WriteUInt(entity:EntIndex(), 16)
    						net.WriteString(key)
    						net.WriteType(data[key])
    						bytes = bytes + (net.BytesWritten() or 0)
    					net.Send(ply)
    					count = count + 1
    				end
    			end
    		end
    	end
    end)
	
    function playerMeta:GetLocalVar(key, default)
    	if (zb.net.locals[self] and zb.net.locals[self][key] != nil) then
    		return zb.net.locals[self][key]
    	end

    	return default
    end

    function playerMeta:SetLocalVar(key, value)
    	if (CheckBadType(key, value)) then return end

    	zb.net.locals[self] = zb.net.locals[self] or {}
    	zb.net.locals[self][key] = value

    	net.Start("zbLocalVarSet")
    		net.WriteString(key)
    		net.WriteType(value)
    	net.Send(self)
    end

    function entityMeta:GetNetVar(key, default)
    	if (zb.net.list[self] and zb.net.list[self][key] != nil) then
    		return zb.net.list[self][key]
    	end

    	return default
    end

    function entityMeta:SetNetVar(key, value, receiver)
    	if (CheckBadType(key, value)) then return end

		zb.net.list[self] = zb.net.list[self] or {}

		--if not hg.IsChanged(value, key, zb.net.list[self]) then return end

    	if (zb.net.list[self][key] != value) then
    		zb.net.list[self][key] = value 
    	end

		local sent = sentVars[self]
		if receiver == nil then
			local token = Token(value)
			if token ~= nil and sent and sent[key] == token then return end
			if not sent then sent = {} sentVars[self] = sent end
			sent[key] = token
		elseif sent then
			sent[key] = nil -- one client has something else now, so the next broadcast has to go out
		end

		self:SendNetVar(key, receiver)
	end

    function entityMeta:SendNetVar(key, receiver)
    	net.Start("zbNetVarSet")
    	net.WriteUInt(self:EntIndex(), 16)
    	net.WriteString(key)
    	net.WriteType(zb.net.list[self] and zb.net.list[self][key])

    	if (receiver == nil) then
    		net.Broadcast()
    	else
    		net.Send(receiver)
    	end
    end

    function entityMeta:ClearNetVars(receiver)
    	local had = zb.net.list[self] ~= nil or sentVars[self] ~= nil
    	zb.net.list[self] = nil
    	zb.net.locals[self] = nil
    	sentVars[self] = nil
    	if not had then return end -- this used to go to everybody for every shell, gib and effect that was removed

    	net.Start("zbNetVarDelete")
    	net.WriteUInt(self:EntIndex(), 16)

    	if (receiver == nil) then
    		net.Broadcast()
    	else
    		net.Send(receiver)
    	end
    end
	
	hook.Add("EntityRemoved","ZB_clear_net",function(ent,fullUpdate)
		ent:ClearNetVars()
	end)

	hook.Add("PlayerDisconnected","ZB_clear_net",function(ply)
		ply:ClearNetVars()
	end)
end