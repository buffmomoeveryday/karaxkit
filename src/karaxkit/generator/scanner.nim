import std/[algorithm, os, sequtils, strutils]
import ../types

proc parseSegment(raw: string): RouteSegment =
  if raw.startsWith('[') and raw.endsWith(']') and raw.len > 2:
    return RouteSegment(kind: skDynamic, value: raw[1 .. ^2])
  RouteSegment(kind: skStatic, value: raw)

proc toRoutePath(segments: seq[RouteSegment]): string =
  if segments.len == 0:
    return "/"
  "/" & segments.mapIt(it.value).join("/")

proc toModuleName(relPath: string): string =
  var moduleName = relPath.replace('\\', '/').replace(".nim", "")
  moduleName = moduleName.multiReplace(
    ("[", "_"),
    ("]", ""),
    ("-", "_")
  )
  moduleName

proc routeFromFile(routesDir, filePath: string): RouteRecord =
  let relPath = relativePath(filePath, routesDir).replace('\\', '/')
  let stem = relPath.replace(".nim", "")
  let pieces = stem.split('/')

  var routeSegments: seq[RouteSegment] = @[]
  for piece in pieces:
    if piece == "index":
      continue
    routeSegments.add(parseSegment(piece))

  var paramNames: seq[string] = @[]
  for segment in routeSegments:
    if segment.kind == skDynamic:
      paramNames.add(segment.value)

  let moduleName = toModuleName(relPath)
  let routePath = toRoutePath(routeSegments)

  RouteRecord(
    routePath: routePath,
    sourceFile: filePath,
    moduleName: moduleName,
    segments: routeSegments,
    paramNames: paramNames
  )

proc collectLayoutChain(routesDir, filePath: string): seq[string] =
  let relPath = relativePath(filePath, routesDir).replace('\\', '/')
  let relDir = parentDir(relPath)

  let rootLayout = routesDir / "_layout.nim"
  if fileExists(rootLayout):
    result.add("_layout.nim")

  if relDir == ".":
    return result

  var current = routesDir
  for part in relDir.split('/'):
    current = current / part
    let layoutPath = current / "_layout.nim"
    if fileExists(layoutPath):
      result.add(relativePath(layoutPath, routesDir).replace('\\', '/'))

proc routeCmp(a, b: RouteRecord): int =
  let dynamicA = a.paramNames.len
  let dynamicB = b.paramNames.len
  if dynamicA != dynamicB:
    return cmp(dynamicA, dynamicB)
  cmp(a.routePath, b.routePath)

proc scanRoutes*(routesDir: string): ScannedProject =
  var discovered: seq[RouteRecord] = @[]
  for filePath in walkDirRec(routesDir):
    if filePath.splitFile.ext != ".nim":
      continue
    let fileName = filePath.splitFile.name
    if fileName == "_layout":
      continue
    if fileName.startsWith("_"):
      continue

    var route = routeFromFile(routesDir, filePath)
    route.layoutChain = collectLayoutChain(routesDir, filePath)
    discovered.add(route)

  discovered.sort(routeCmp)
  var globalLayout = ""
  let globalLayoutPath = routesDir / "_layout.nim"
  if fileExists(globalLayoutPath):
    globalLayout = "_layout.nim"

  ScannedProject(routes: discovered, globalLayout: globalLayout)
