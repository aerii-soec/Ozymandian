local M = {}
function M.bind(track, handlers)
    local connections = {}
    for marker, handler in pairs(handlers) do
        table.insert(connections, track:GetMarkerReachedSignal(marker):Connect(handler))
    end
    return function()
        for _, connection in ipairs(connections) do connection:Disconnect() end
        table.clear(connections)
    end
end
return M
