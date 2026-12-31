local app = import "LrApplication"
local tasks = import "LrTasks"
local dialogs = import "LrDialogs"
local paths = import "LrPathUtils"

tasks.startAsyncTask(function()
    local picks = dialogs.runOpenPanel {
        title = "Choose Framepick.tsv beside the imported copies",
        fileTypes = {"tsv"}, allowsMultipleSelection = false,
        canChooseFiles = true, canChooseDirectories = false
    }
    if not picks or not picks[1] then return end
    local folder = paths.parent(picks[1])
    local handle = io.open(picks[1], "r")
    if not handle or handle:read("*l") ~= "Framepick-v1" then
        if handle then handle:close() end
        dialogs.message("Invalid Framepick manifest")
        return
    end
    local catalog = app.activeCatalog()
    local changes, seen = {}, {}
    local missing, same, conflicts = 0, 0, 0
    for line in handle:lines() do
        local stars, file = line:match("^([1-5])\t([^/\\:%c]+)$")
        if not file or file == "." or file == ".." or seen[file] then
            handle:close()
            dialogs.message("Invalid name or duplicate row. No ratings changed.")
            return
        end
        seen[file] = true
        local path = paths.child(folder, file)
        local photo = catalog:findPhotoByPath(path)
        if not photo or photo:getRawMetadata("path") ~= path then
            missing = missing + 1
        else
            local old = photo:getRawMetadata("rating") or 0
            if old == tonumber(stars) then
                same = same + 1
            else
                if old > 0 then conflicts = conflicts + 1 end
                table.insert(changes, {photo = photo, stars = tonumber(stars), old = old, path = path})
            end
        end
    end
    handle:close()
    local detail = string.format("%d changes, including %d existing ratings. %d unchanged, %d unmatched (including hidden JPEG companions).\n%s", #changes, conflicts, same, missing, folder)
    if #changes == 0 then dialogs.message("No changes", detail); return end
    if dialogs.confirm("Apply Framepick stars?", detail, "Apply", "Cancel") ~= "ok" then return end
    local applied = 0
    catalog:withWriteAccessDo("Apply Framepick ratings", function()
        for _, item in ipairs(changes) do
            if item.photo:getRawMetadata("path") == item.path and
                (item.photo:getRawMetadata("rating") or 0) == item.old then
                item.photo:setRawMetadata("rating", item.stars)
                applied = applied + 1
            end
        end
    end)
    dialogs.message(string.format("Updated %d of %d ratings.", applied, #changes))
end)
