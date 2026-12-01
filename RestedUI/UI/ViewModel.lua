local ADDON, ns = ...

-- Reines Ansichtsmodell des Guide-Fensters (ohne WoW-API).
local VM = {}
ns.ViewModel = VM

VM.H = {
  header = 54, progress = 17, cardChrome = 24, npcRow = 56, task = 30,
  sectionTitle = 22, nextRow = 24, sideRow = 24, footer = 44, noguideBody = 96,
  maxHeight = 620,
}
VM.MAX_NEXT = 3

local function isOpen(task)
  return not (task.completed or task.skipped)
end

function VM.OpenTasks(step)
  local out = {}
  for _, t in ipairs(step and step.tasks or {}) do
    if isOpen(t) then out[#out + 1] = t end
  end
  return out
end

function VM.Build(guide, activeSteps, currentIndex, upcoming, opts)
  local L = ns.L
  local nextCount = opts and opts.nextCount or VM.MAX_NEXT
  local showSide = not (opts and opts.showSide == false)
  local vm = { state = "noguide", side = {}, next = {}, progress = 0 }
  if not guide or guide.isEmpty then return vm end
  vm.state = "ok"
  vm.title = guide.displayName

  local main
  for _, s in ipairs(activeSteps or {}) do
    if s.index == currentIndex then main = s end
  end
  if not main then
    for _, s in ipairs(activeSteps or {}) do
      if not main or (s.index or 0) > (main.index or 0) then main = s end
    end
  end
  vm.main = main

  for _, s in ipairs(activeSteps or {}) do
    if showSide and s ~= main and #VM.OpenTasks(s) > 0 then vm.side[#vm.side + 1] = s end
  end

  for i = 1, math.min(nextCount, #(upcoming or {})) do
    vm.next[i] = upcoming[i]
  end

  local total = guide.stepCount or 0
  local cur = currentIndex or (main and main.index) or 0
  if total > 0 then
    vm.stepLabel = string.format(L.STEP_X_OF_Y, cur, total)
    vm.progress = math.max(0, math.min(1, cur / total))
  end
  return vm
end

function VM.Height(vm, opts)
  local H = VM.H
  local max = (opts and opts.maxHeight) or H.maxHeight
  local h = H.header + H.progress
  if vm.state ~= "ok" then
    h = h + H.noguideBody
  else
    if vm.main then
      h = h + H.cardChrome + #vm.main.tasks * H.task
      if vm.main.npc or vm.main.location then h = h + H.npcRow end
    end
    if #vm.side > 0 then
      h = h + H.sectionTitle
      for _, s in ipairs(vm.side) do h = h + #VM.OpenTasks(s) * H.sideRow end
    end
    if #vm.next > 0 then
      h = h + H.sectionTitle + #vm.next * H.nextRow
    end
    h = h + H.footer
  end
  if h > max then return max, true end
  return h, false
end
