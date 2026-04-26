import std/[os, sets, strutils]
import ../types

type
  WrapperRef = object
    token: string
    filePath: string

proc quote(value: string): string =
  "\"" & value.replace("\\", "\\\\").replace("\"", "\\\"") & "\""

proc sanitizeToken(value: string): string =
  for ch in value:
    if ch in {'a'..'z'} or ch in {'A'..'Z'} or ch in {'0'..'9'}:
      result.add(ch)
    else:
      result.add('_')
  while "__" in result:
    result = result.replace("__", "_")
  result = result.strip(chars = {'_'})
  if result.len == 0:
    result = "generated"
  if result[0] in {'0'..'9'}:
    result = "m_" & result

proc toIncludePath(filePath, fromDir: string): string =
  relativePath(filePath, fromDir).replace('\\', '/')

proc collectWrappers(project: ScannedProject, routesDir: string): seq[WrapperRef] =
  var seen = initHashSet[string]()

  for route in project.routes:
    let routeToken = "route_" & sanitizeToken(route.moduleName)
    if not seen.contains(routeToken):
      seen.incl(routeToken)
      result.add(WrapperRef(token: routeToken, filePath: route.sourceFile))

    for layout in route.layoutChain:
      let layoutPath = routesDir / layout
      let layoutToken = "layout_" & sanitizeToken(layout.replace(".nim", ""))
      if not seen.contains(layoutToken):
        seen.incl(layoutToken)
        result.add(WrapperRef(token: layoutToken, filePath: layoutPath))

proc writeWrapperModules(project: ScannedProject, routesDir, modulesDir: string): seq[WrapperRef] =
  createDir(modulesDir)
  result = collectWrappers(project, routesDir)
  for item in result:
    let wrapperPath = modulesDir / (item.token & ".nim")
    let includePath = toIncludePath(item.filePath, modulesDir)
    writeFile(wrapperPath, "include " & quote(includePath) & "\n")

proc routeModuleToken(route: RouteRecord): string =
  "route_" & sanitizeToken(route.moduleName)

proc routeLeafCallExpr(route: RouteRecord): string =
  let routeToken = routeModuleToken(route)
  if route.paramNames.len == 0:
    return routeToken & ".page()"

  var args: seq[string] = @[]
  for param in route.paramNames:
    args.add("params[" & quote(param) & "]")
  routeToken & ".page(" & args.join(", ") & ")"

proc emitDispatchCase(
    project: ScannedProject;
    procSuffix: string
): string =
  var seen = initHashSet[string]()
  for route in project.routes:
    if seen.contains(route.moduleName):
      continue
    seen.incl(route.moduleName)
    let tok = routeModuleToken(route)
    result.add("  of " & quote(route.moduleName) & ":\n")
    result.add(
      "    when compiles(" & tok & "." & procSuffix & "()): " & tok & "." & procSuffix & "()\n"
    )
  if result.len == 0:
    result = "  else: discard\n"
  else:
    result.add("  else: discard\n")

proc layoutToken(layout: string): string =
  "layout_" & sanitizeToken(layout.replace(".nim", ""))

proc emitRuntimeModule*(project: ScannedProject, wrappers: seq[WrapperRef]): string =
  var importLine = ""
  if wrappers.len > 0:
    var names: seq[string] = @[]
    for item in wrappers:
      names.add(item.token)
    importLine = "import modules/[" & names.join(", ") & "]\n"

  let dispatchDismountBody = emitDispatchCase(project, "onDestroy")
  let dispatchMountBody = emitDispatchCase(project, "onMount")

  result = "import std/[strutils, tables]\n" &
    "import dom\n" &
    "import karax/[karax, karaxdsl, vdom]\n" &
    importLine & "\n" &
    "include \"generated_routes.nim\"\n\n" &
    "proc currentRoutePath*(): string =\n" &
    "  let loc = window.location\n" &
    "  let h = $loc.hash\n" &
    "  if h.len > 1 and (h[1] == '/' or $loc.protocol == \"file:\"):\n" &
    "    var rest = h[1 .. ^1]\n" &
    "    if rest.len == 0:\n" &
    "      return \"/\"\n" &
    "    if rest[0] != '/':\n" &
    "      rest = \"/\" & rest\n" &
    "    return rest\n" &
    "  if $loc.protocol == \"file:\":\n" &
    "    return \"/\"\n" &
    "  var p = $loc.pathname\n" &
    "  if p.len == 0:\n" &
    "    return \"/\"\n" &
    "  if p[0] != '/':\n" &
    "    p = \"/\" & p\n" &
    "  if p == \"/index.html\":\n" &
    "    return \"/\"\n" &
    "  return p\n\n" &
    "proc splitPath(path: string): seq[string] =\n" &
    "  let normalized = path.strip(chars = {'/'})\n" &
    "  if normalized.len == 0:\n" &
    "    return @[]\n" &
    "  normalized.split('/')\n\n" &
    "proc resolveRoute(path: string): tuple[found: bool, route: RouteRecord, params: Table[string, string]] =\n" &
    "  let parts = splitPath(path)\n" &
    "  for route in generatedRoutes():\n" &
    "    if route.segments.len != parts.len:\n" &
    "      continue\n" &
    "    var ok = true\n" &
    "    var params = initTable[string, string]()\n" &
    "    for idx, segment in route.segments:\n" &
    "      let value = parts[idx]\n" &
    "      case segment.kind\n" &
    "      of skStatic:\n" &
    "        if segment.value != value:\n" &
    "          ok = false\n" &
    "      of skDynamic:\n" &
    "        params[segment.value] = value\n" &
    "      if not ok:\n" &
    "        break\n" &
    "    if ok:\n" &
    "      return (true, route, params)\n" &
    "  (false, RouteRecord(), initTable[string, string]())\n\n" &
    "var kxkMountedPath: string\n" &
    "var kxkMountedModule: string\n\n" &
    "proc kxkDispatchDismount*(moduleName: string) =\n" &
    "  case moduleName\n" &
    dispatchDismountBody & "\n" &
    "proc kxkDispatchMount*(moduleName: string) =\n" &
    "  case moduleName\n" &
    dispatchMountBody & "\n" &
    "proc karaxkitRouteAfterRender*() =\n" &
    "  let path = currentRoutePath()\n" &
    "  let m = resolveRoute(path)\n" &
    "  if not m.found:\n" &
    "    if kxkMountedModule.len > 0:\n" &
    "      kxkDispatchDismount(kxkMountedModule)\n" &
    "    kxkMountedPath = \"\"\n" &
    "    kxkMountedModule = \"\"\n" &
    "    return\n" &
    "  let modname = m.route.moduleName\n" &
    "  if kxkMountedPath == path and kxkMountedModule == modname:\n" &
    "    return\n" &
    "  kxkDispatchMount(modname)\n" &
    "  kxkMountedPath = path\n" &
    "  kxkMountedModule = modname\n\n" &
    "template karaxkitSetRenderer*(appRenderer: proc (): VNode; root: cstring = cstring\"ROOT\") =\n" &
    "  setRenderer(appRenderer, root, karaxkitRouteAfterRender)\n\n" &
    "proc renderMatchedRoute(route: RouteRecord, params: Table[string, string]): VNode =\n" &
    "  case route.moduleName\n"

  for route in project.routes:
    result.add("  of " & quote(route.moduleName) & ":\n")
    result.add("    " & routeLeafCallExpr(route) & "\n")

  result.add(
    "  else:\n" &
    "    buildHtml(tdiv):\n" &
    "      h1:\n" &
    "        text \"Unknown route module\"\n\n" &
    "proc applyRouteLayouts(route: RouteRecord, node: VNode): VNode =\n" &
    "  result = node\n" &
    "  if route.layoutChain.len == 0:\n" &
    "    return result\n" &
    "  for idx in countdown(route.layoutChain.high, 0):\n" &
    "    let layout = route.layoutChain[idx]\n" &
    "    case layout\n"
  )

  var emittedLayouts = initHashSet[string]()
  for route in project.routes:
    for layout in route.layoutChain:
      if emittedLayouts.contains(layout):
        continue
      emittedLayouts.incl(layout)
      result.add("    of " & quote(layout) & ":\n")
      result.add("      result = " & layoutToken(layout) & ".renderLayout(result)\n")

  result.add(
    "    else:\n" &
    "      discard\n\n" &
    "proc renderRoute*(path: string): VNode =\n" &
    "  let matched = resolveRoute(path)\n" &
    "  if not matched.found:\n" &
    "    if kxkMountedModule.len > 0:\n" &
    "      kxkDispatchDismount(kxkMountedModule)\n" &
    "      kxkMountedPath = \"\"\n" &
    "      kxkMountedModule = \"\"\n" &
    "    return buildHtml(tdiv):\n" &
    "      h1:\n" &
    "        text \"404\"\n" &
    "      p:\n" &
    "        text \"Route not found: \" & path\n" &
    "  let modname = matched.route.moduleName\n" &
    "  if kxkMountedModule.len > 0 and (kxkMountedPath != path or kxkMountedModule != modname):\n" &
    "    kxkDispatchDismount(kxkMountedModule)\n" &
    "  let leaf = renderMatchedRoute(matched.route, matched.params)\n" &
    "  applyRouteLayouts(matched.route, leaf)\n"
  )

proc writeRuntimeModule*(project: ScannedProject, routesDir, runtimePath: string) =
  let runtimeDir = parentDir(runtimePath)
  let modulesDir = runtimeDir / "modules"
  createDir(runtimeDir)
  let wrappers = writeWrapperModules(project, routesDir, modulesDir)
  writeFile(runtimePath, emitRuntimeModule(project, wrappers))
