import std/[os, osproc, strutils, tables, unittest]
import karaxkit
import karaxkit/cli/main
import karaxkit/dev/hotreload
import karaxkit/generator/[emitter, runtime_emitter, route_handler_emitter, scanner]
import karaxkit/routepath_parse
import karaxkit/route_link
import karaxkit/dev/tailwind

suite "karaxkit runtime":
  test "legacy add API stays available":
    check add(5, 5) == 10

  test "router resolves dynamic params":
    let routes = @[
      RouteRecord(
        routePath: "/users/id",
        sourceFile: "users/[id].nim",
        moduleName: "users_id",
        segments: @[
          RouteSegment(kind: skStatic, value: "users"),
          RouteSegment(kind: skDynamic, value: "id")
        ],
        paramNames: @["id"]
      )
    ]
    let router = initRouter(routes)
    let result = router.resolve("/users/42")
    check result.found
    check result.params["id"] == "42"

  test "layout composition order is global then nested":
    let route = RouteRecord(layoutChain: @["users/_layout.nim"])
    let layoutOrder = resolveLayoutOrder("_layout.nim", route)

    var registry = initTable[string, LayoutRenderer]()
    registry["_layout.nim"] = proc(content: string): string = "[global]" & content & "[/global]"
    registry["users/_layout.nim"] = proc(content: string): string = "[users]" & content & "[/users]"
    let rendered = applyLayouts(layoutOrder, registry, "leaf")
    check rendered == "[global][users]leaf[/users][/global]"

suite "route path parse":
  test "user pattern matches scanner-style path":
    let segs = parseUserRouteString("/users/[id]")
    check internalPathFromSegs(segs) == "/users/id"
    check paramNamesInOrder(segs) == @["id"]

  test "root pattern":
    check internalPathFromSegs(parseUserRouteString("/")) == "/"
    check internalPathFromSegs(parseUserRouteString("")) == "/"

suite "scanner and manifest":
  let fixtureRoutesDir = getCurrentDir() / "tests/fixtures/sample_app/routes"

  test "scanner picks static, dynamic, and layouts":
    let scanned = scanRoutes(fixtureRoutesDir)
    check scanned.routes.len == 3
    check scanned.globalLayout == "_layout.nim"
    var foundDynamic = false
    for route in scanned.routes:
      if route.sourceFile.endsWith("users/[id].nim"):
        foundDynamic = true
        check route.routePath == "/users/id"
        check route.paramNames == @["id"]
        check route.layoutChain == @["_layout.nim", "users/_layout.nim"]
    check foundDynamic

  test "manifest emission includes generatedRoutes proc":
    let scanned = scanRoutes(fixtureRoutesDir)
    let manifest = emitManifest(scanned)
    check "proc generatedRoutes*()" in manifest
    check "const globalLayout*" in manifest
    check "RouteRecord(" in manifest

  test "runtime module generation creates wrappers and render entrypoint":
    let sandbox = getCurrentDir() / "tests/.tmp/runtime-gen"
    let runtimeFile = sandbox / ".karaxkit/runtime_routes.nim"
    let rhFile = sandbox / ".karaxkit/karaxkit_routes.nim"
    let manifestFile = sandbox / ".karaxkit/generated_routes.nim"
    if dirExists(sandbox):
      removeDir(sandbox)

    let scanned = scanRoutes(fixtureRoutesDir)
    writeManifest(scanned, manifestFile)
    writeRuntimeModule(scanned, fixtureRoutesDir, runtimeFile)
    writeRouteHandlerModule(scanned, rhFile)
    check fileExists(runtimeFile)
    check fileExists(rhFile)
    
    let rhText = readFile(rhFile)
    
    check "macro route*" in rhText
    check "import std/macros" in rhText
    check "RouteTableRow" in rhText
    check "/users/id" in rhText

    var wrapperCount = 0
    for path in walkDirRec(sandbox / ".karaxkit/modules"):
      if path.endsWith(".nim"):
        inc wrapperCount
    check wrapperCount >= 3

    let runtimeText = readFile(runtimeFile)
    check "proc renderRoute*(" in runtimeText
    check "renderMatchedRoute" in runtimeText
    check "karaxkitRouteAfterRender" in runtimeText
    check "karaxkitSetRenderer" in runtimeText
    check "kxkDispatchMount" in runtimeText
    check "onMount" in runtimeText
    check "onDismount" in runtimeText
    check "h[1] == '/'" in runtimeText

    if dirExists(sandbox):
      removeDir(sandbox)

  test "clientRouteString prefixes hash for links":
    let tbl = @[
      RouteTableRow(path: "/", paramNames: @[]),
      RouteTableRow(path: "/users/id", paramNames: @["id"]),
    ]
    check clientRouteString(tbl, "/") == "#/"
    check clientRouteString(tbl, "/users/[id]", "42") == "#/users/42"

suite "cli integration":
  test "init scaffolds expected files":
    let sandbox = getCurrentDir() / "tests/.tmp/init-app"
    if dirExists(sandbox):
      removeDir(sandbox)
    let status = init(outDir = sandbox, name = "Sample")
    check status == 0
    check fileExists(sandbox / "sample.nimble")
    check fileExists(sandbox / "src/sample.nim")
    check fileExists(sandbox / "routes/index.nim")
    check fileExists(sandbox / "routes/users/[id].nim")
    check fileExists(sandbox / "config.nims")
    check fileExists(sandbox / "styles/app.css")
    check fileExists(sandbox / "tailwind.config.js")
    check "srcDir        = \"src\"" in readFile(sandbox / "sample.nimble")
    check "bin           = @[\"sample\"]" in readFile(sandbox / "sample.nimble")
    let cfgText = readFile(sandbox / "config.nims")
    check "thisDir()" in cfgText
    check ".karaxkit" in cfgText
    check "nimble.paths" in cfgText
    let mainSrc = readFile(sandbox / "src/sample.nim")
    check "import karaxkit_routes" in mainSrc
    check "karaxkitSetRenderer" in mainSrc
    check "@tailwind base" in readFile(sandbox / "styles/app.css")
    check "./src/**/*.nim" in readFile(sandbox / "tailwind.config.js")
    check "./styles.css" in readFile(sandbox / "sample.nimble")

    let previousDir = getCurrentDir()
    setCurrentDir(sandbox)
    let dumpResult = execCmdEx("nimble dump")
    check dumpResult.exitCode == 0
    setCurrentDir(previousDir)
    let buildStatus = build(
      projectDir = sandbox,
      routesDir = "routes",
      outFile = ".karaxkit/generated_routes.nim",
      skipTailwind = true,
      codegenOnly = true
    )
    check buildStatus == 0
    check fileExists(sandbox / ".karaxkit/generated_routes.nim")
    check fileExists(sandbox / ".karaxkit/runtime_routes.nim")

    if dirExists(sandbox):
      removeDir(sandbox)

  test "routes command and dev once run successfully":
    let fixtureProject = getCurrentDir() / "tests/fixtures/sample_app"
    let generatedDir = fixtureProject / ".karaxkit"
    if dirExists(generatedDir):
      removeDir(generatedDir)

    let routesStatus = routes(routesDir = fixtureProject / "routes")
    check routesStatus == 0

    let devStatus = dev(
      projectDir = fixtureProject,
      routesDir = "routes",
      outFile = ".karaxkit/generated_routes.nim",
      once = true
    )
    check devStatus == 0
    check fileExists(fixtureProject / ".karaxkit/generated_routes.nim")
    if dirExists(generatedDir):
      removeDir(generatedDir)

suite "tailwind integration":
  test "detects when tailwind is enabled via input file":
    let sandbox = getCurrentDir() / "tests/.tmp/tailwind-detect"
    if dirExists(sandbox):
      removeDir(sandbox)
    createDir(sandbox)
    check tailwindEnabled(sandbox) == false

    createDir(sandbox / "styles")
    writeFile(sandbox / "styles/app.css", "@tailwind base;\n")
    check tailwindEnabled(sandbox) == true
    check findInputCss(sandbox) == sandbox / "styles/app.css"

    removeDir(sandbox)

  test "binary path lives under .karaxkit/bin and URL targets pinned release":
    let projectDir = getCurrentDir() / "tests/.tmp/tailwind-paths"
    let binPath = tailwindBinaryPath(projectDir)
    check binPath.startsWith(projectDir / ".karaxkit" / "bin")
    check binPath.endsWith(tailwindAssetName())
    let url = tailwindDownloadUrl()
    check TailwindVersion in url
    check tailwindAssetName() in url
    check url.startsWith("https://github.com/tailwindlabs/tailwindcss/releases/")

suite "hot reload mode classifier":
  test "layout edits trigger full reload fallback":
    let mode = classifyReload(@["routes/users/_layout.nim"])
    check mode == rmFullReload

  test "leaf page edits stay patch mode":
    let mode = classifyReload(@["routes/users/[id].nim"])
    check mode == rmPatch
