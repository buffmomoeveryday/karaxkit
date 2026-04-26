import std/asynchttpserver, std/asyncdispatch, ws, std/sequtils
import std/[mimetypes, os, strutils, httpcore, nativesockets, times]
import ../../dev/tailwind
import ./build

proc runServeCommand*(
  projectDir = ".",
  outDir = "build",
  port = 8080,
  host = "127.0.0.1",
  skipTailwind = false
): int =
  let projectRoot = absolutePath(projectDir)
  let root = projectRoot / outDir

  if not skipTailwind and tailwindEnabled(projectRoot):
    let twCode = runTailwind(projectRoot, watch = false, minify = true)
    if twCode != 0:
      stderr.writeLine("tailwindcss failed with exit code " & $twCode)
      return twCode
    stdout.writeLine("Generated stylesheet: " & (projectRoot / TailwindDefaultOutRel))

  if not dirExists(root):
    stderr.writeLine("Serve directory not found: " & root)
    return 1

  if port < 1 or port > 65535:
    stderr.writeLine("Port must be 1..65535, got: " & $port)
    return 1

  let mimes = newMimetypes()
  var server = newAsyncHttpServer()
  let webRoot = absolutePath(root)
  var clients: seq[WebSocket] = @[]

  proc watchForReload(projectRoot, webRoot: string) {.async.} =
    var lastMod = getTime()
    while true:
      await sleepAsync(500)
      var changed = false
      var needsBuild = false
      try:
        for path in walkDirRec(projectRoot):
          let tmp = path.replace("\\", "/") # normalise Windows just in case
          if "/build/" in tmp or "/.karaxkit/" in tmp or "/nimcache/" in tmp:
            continue
          if path.endsWith(".nim") or path.endsWith(".css") or path.endsWith(".html"):
            let pInfo = getFileInfo(path)
            if pInfo.lastWriteTime > lastMod:
              changed = true
              needsBuild = true
              break
              
        if not changed:
          for path in walkDirRec(webRoot):
            let pInfo = getFileInfo(path)
            if pInfo.lastWriteTime > lastMod:
              changed = true
              break
      except CatchableError:
        discard
      
      if changed:
        lastMod = getTime()
        if needsBuild:
          stdout.writeLine("karaxkit: File change detected, rebuilding...")
          let code = runBuildCommand(
            projectDir = projectDir,
            routesDir = "routes",
            outFile = ".karaxkit/generated_routes.nim",
            codegenOnly = false,
            skipTailwind = skipTailwind
          )
          if code != 0:
            stderr.writeLine("karaxkit: Build failed with code " & $code)
            
        for w in clients:
          if w.readyState == Open:
            try:
              await w.send("reload")
            except CatchableError:
              discard
        clients.keepItIf(it.readyState == Open)

  proc handle(r: Request) {.async.} =
    if r.url.path == "/karaxkit-hmr":
      try:
        var ws = await newWebSocket(r)
        clients.add(ws)
        while ws.readyState == Open:
          discard await ws.receiveStrPacket()
      except WebSocketError:
        discard
      except CatchableError:
        discard
      return

    if r.reqMethod notin {HttpGet, HttpHead}:
      await r.respond(Http405, "Method not allowed\n")
      return

    if r.url.path.contains(".."):
      await r.respond(Http400, "Invalid path\n")
      return

    var rel = r.url.path
    if rel.len == 0 or rel == "/":
      rel = "index.html"
    else:
      rel = rel[1 .. ^1]

    var filePath = webRoot / rel
    if not isRelativeTo(absolutePath(filePath), webRoot):
      await r.respond(Http404, "Not found\n")
      return

    if not fileExists(filePath):
      let fallbackPath = webRoot / "index.html"
      if fileExists(fallbackPath):
        filePath = fallbackPath
      else:
        await r.respond(Http404, "Not found\n")
        return

    var body: string
    try:
      body = readFile(filePath)
    except OSError as e:
      await r.respond(Http500, e.msg & "\n")
      return

    var ext = splitFile(filePath).ext
    if ext.len == 0:
      ext = ".html"
    let ct = mimes.getMimetype(ext, "application/octet-stream")
    var headers = newHttpHeaders()
    headers["Content-Type"] = ct

    if ext == ".html":
      let injection = """
<script>
  (function() {
    var ws = new WebSocket("ws://" + location.host + "/karaxkit-hmr");
    ws.onmessage = function(ev) {
      if (ev.data === "reload") {
        console.log("karaxkit: hot reload event, refreshing...");
        location.reload();
      }
    };
    ws.onclose = function() {
      console.log("karaxkit: disconnected from HMR server");
    };
  })();
</script>
</body>
"""
      if body.contains("</body>"):
        body = body.replace("</body>", injection)
      else:
        body.add(injection.replace("</body>", "")) # add it at the end if not found

    if r.reqMethod == HttpGet:
      await r.respond(Http200, body, headers)
    else:
      await r.respond(Http200, "", headers)

  proc main {.async.} =
    asyncCheck watchForReload(projectRoot, webRoot)
    let p = Port(port.uint16)
    server.listen(p, address = host, domain = nativesockets.AF_INET)
    let bound = $server.getPort
    let url = "http://" & host & ":" & bound & "/"
    stdout.writeLine("Serving " & root)
    stdout.writeLine("Open: " & url)
    stdout.writeLine("Hot reloading enabled!")
    while true:
      if server.shouldAcceptRequest():
        await server.acceptRequest(handle)
      else:
        await sleepAsync(500)

  try:
    waitFor main()
  except CatchableError as e:
    stderr.writeLine(e.msg)
    return 1
  0
