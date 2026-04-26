import std/macros
import routepath_parse

type
  RouteTableRow* = object
    path*: string
    paramNames*: seq[string]

  RouteCheck* = object
    segs*: seq[RouteSeg]
    pnames*: seq[string]
    ok*: bool
    registeredList*: string

proc routePathAst*(segs: seq[RouteSeg], values: NimNode): NimNode =
  if segs.len == 0:
    return newLit"/"
  var vi = 0
  var n: NimNode
  for i, s in segs:
    if s.kind == RouteSegKind.rskStatic:
      if i == 0:
        n = infix(newLit"/", "&", newLit s.text)
      else:
        n = infix(n, "&", infix(newLit"/", "&", newLit s.text))
    else:
      if vi >= len(values):
        return newCall(
          newIdentNode"raise",
          newCall(newIdentNode"new", newIdentNode"ValueError", newLit"route: missing value")
        )
      let d = values[vi]
      inc vi
      let rhs = newCall(newIdentNode"$", d)
      if i == 0:
        n = infix(newLit"/", "&", rhs)
      else:
        n = infix(n, "&", infix(newLit"/", "&", rhs))
  result = n

proc fillRouteCheck(path: string, table: static[seq[RouteTableRow]]): RouteCheck =
  result.segs = parseUserRouteString(path)
  result.pnames = paramNamesInOrder(result.segs)
  let internalP = internalPathFromSegs(result.segs)
  var names = ""
  for r in table:
    if names.len > 0:
      names.add "; "
    names.add r.path
    if r.path == internalP and r.paramNames == result.pnames:
      result.ok = true
  result.registeredList = names

proc verifyRoute*(
  table: static[seq[RouteTableRow]], path: static string
): RouteCheck =
  result = fillRouteCheck(path, table)

proc routePatternOk*(table: openArray[RouteTableRow], path: string): bool =
  let segs = parseUserRouteString(path)
  let internalP = internalPathFromSegs(segs)
  let pnames = paramNamesInOrder(segs)
  for r in table:
    if r.path == internalP and r.paramNames == pnames:
      return true
  false

proc ensureKnownRoute*(table: openArray[RouteTableRow], path: string) =
  if not routePatternOk(table, path):
    raise newException(ValueError, "no such app route: " & path)

proc buildPathFromSegsCore*(segs: seq[RouteSeg], values: openArray[string]): string =
  var nd = 0
  for s in segs:
    if s.kind == RouteSegKind.rskDynamic:
      inc nd
  if nd != values.len:
    raise newException(
      ValueError, "route: expected " & $nd & " value(s), got " & $values.len
    )
  if segs.len == 0:
    return "/"
  var vi = 0
  for i, s in segs:
    if s.kind == RouteSegKind.rskStatic:
      if i == 0:
        result = "/" & s.text
      else:
        result.add '/'
        result.add s.text
    else:
      if i == 0:
        result = "/" & values[vi]
      else:
        result.add '/'
        result.add values[vi]
      inc vi

proc buildPathFromSegs*(segs: seq[RouteSeg], values: varargs[string, `$`]): string =
  var sl = newSeq[string](values.len)
  var j = 0
  for x in values:
    sl[j] = x
    inc j
  result = buildPathFromSegsCore(segs, sl)

proc buildPathFromSegs*(segs: seq[RouteSeg]): string =
  buildPathFromSegsCore(segs, newSeq[string]())

proc clientRouteString*(
  table: openArray[RouteTableRow], p: string, values: varargs[string, `$`]
): string =
  ensureKnownRoute(table, p)
  var sl = newSeq[string](values.len)
  var j = 0
  for x in values:
    sl[j] = x
    inc j
  result = "#" & buildPathFromSegsCore(parseUserRouteString(p), sl)

export RouteTableRow, verifyRoute, RouteCheck, routePathAst,
       buildPathFromSegs, buildPathFromSegsCore,
       ensureKnownRoute, routePatternOk, clientRouteString
