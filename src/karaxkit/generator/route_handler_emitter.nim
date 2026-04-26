import std/[os, strutils]
import ../types
import emitter

const
  kParseSrc = staticRead"../routepath_parse.nim"
  kLinkSrc = staticRead"../route_link.nim"

proc mergedRouteSupportSource*(): string =
  result = kParseSrc & "\n" & kLinkSrc.multiReplace(
    [("import routepath_parse\n", ""), ("import routepath_parse", "")]
  )

proc writeRouteSupportFile*(outPath: string) =
  createDir(parentDir(outPath))
  writeFile(outPath, mergedRouteSupportSource())

proc emitRouteHandlerModule*(project: ScannedProject): string =
  var rows: seq[string] = @[]
  for r in project.routes:
    let ps = if r.paramNames.len == 0: "@[]" else: emitSeq(r.paramNames)
    rows.add(
      "  RouteTableRow(path: " & quote(r.routePath) & ", paramNames: " & ps & ")"
    )
  let tableBody =
    if rows.len == 0: "  @[]"
    else: "  @[\n" & rows.join(",\n") & "\n  ]"
  "import std/macros\n" &
  "import ./karaxkit_route_support\n\n" &
  "const karaxkitRouteTable* = " & tableBody & "\n\n" &
  "macro route*(p: static string, v: varargs[string, `$`]): string =\n" &
  "  let segs = parseUserRouteString(p)\n" &
  "  let internalP = internalPathFromSegs(segs)\n" &
  "  let pnames = paramNamesInOrder(segs)\n" &
  "  var ok = false\n" &
  "  var names = \"\"\n" &
  "  for r in karaxkitRouteTable:\n" &
  "    if names.len > 0: names.add \"; \"\n" &
  "    names.add r.path\n" &
  "    if r.path == internalP and r.paramNames == pnames: ok = true\n" &
  "  if not ok:\n" &
  "    error \"no such app route: \" & p & \" (have: \" & names & \")\"\n" &
  "  let lit = p\n" &
  "  result = quote do:\n" &
  "    clientRouteString(karaxkitRouteTable, `lit`, `v`)\n\n" &
  "export karaxkitRouteTable, route\n"

proc writeRouteHandlerModule*(project: ScannedProject, outputPath: string) =
  let d = parentDir(outputPath)
  createDir(d)
  writeRouteSupportFile(d / "karaxkit_route_support.nim")
  writeFile(outputPath, emitRouteHandlerModule(project))
