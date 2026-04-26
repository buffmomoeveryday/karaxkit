import std/[os, tables, times]
import ../generator/[emitter, route_handler_emitter, scanner]

type
  ReloadMode* = enum
    rmPatch,
    rmFullReload

  FileSnapshot* = object
    files*: Table[string, Time]

  DevOptions* = object
    projectDir*: string
    routesDir*: string
    manifestOut*: string
    intervalMs*: int
    once*: bool
    maxTicks*: int

proc collectFiles(dir: string): seq[string] =
  if not dirExists(dir):
    return @[]
  for path in walkDirRec(dir):
    if path.splitFile.ext == ".nim":
      result.add(path)

proc initSnapshot(dir: string): FileSnapshot =
  result.files = initTable[string, Time]()
  for path in collectFiles(dir):
    result.files[path] = getLastModificationTime(path)

proc pollChanges*(snapshot: var FileSnapshot, dir: string): seq[string] =
  let files = collectFiles(dir)
  var seen = initTable[string, bool]()

  for path in files:
    seen[path] = true
    let stamp = getLastModificationTime(path)
    if not snapshot.files.hasKey(path):
      snapshot.files[path] = stamp
      result.add(path)
    elif snapshot.files[path] != stamp:
      snapshot.files[path] = stamp
      result.add(path)

  var removed: seq[string] = @[]
  for path in snapshot.files.keys:
    if not seen.hasKey(path):
      removed.add(path)
  for path in removed:
    snapshot.files.del(path)
    result.add(path)

proc classifyReload*(changedFiles: seq[string]): ReloadMode =
  for path in changedFiles:
    let name = path.splitFile.name
    if name == "_layout" or name == "main":
      return rmFullReload
  rmPatch

proc rebuildManifest(options: DevOptions): int =
  if not dirExists(options.routesDir):
    stderr.writeLine("Routes directory does not exist: " & options.routesDir)
    return 1
  let scanned = scanRoutes(options.routesDir)
  writeManifest(scanned, options.manifestOut)
  let routeHandlerPath = parentDir(options.manifestOut) / "karaxkit_routes.nim"
  writeRouteHandlerModule(scanned, routeHandlerPath)
  0

proc runDevSession*(options: DevOptions): int =
  let buildStatus = rebuildManifest(options)
  if buildStatus != 0:
    return buildStatus
  stdout.writeLine("karaxkit: route manifest generated at " &
      options.manifestOut)

  if options.once:
    return 0

  var snapshot = initSnapshot(options.routesDir)
  var ticks = 0
  while true:
    sleep(options.intervalMs)
    let changed = pollChanges(snapshot, options.routesDir)
    if changed.len > 0:
      let mode = classifyReload(changed)
      let status = rebuildManifest(options)
      if status != 0:
        return status
      if mode == rmPatch:
        stdout.writeLine("karaxkit: HMR patch event (" & $changed.len & " file changes)")
      else:
        stdout.writeLine("karaxkit: fallback full reload (" & $changed.len & " file changes)")
    inc ticks
    if options.maxTicks > 0 and ticks >= options.maxTicks:
      return 0
