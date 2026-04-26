import std/strutils

type
  RouteSegKind* = enum
    rskStatic
    rskDynamic

  RouteSeg* = object
    case kind*: RouteSegKind
    of rskStatic:
      text*: string
    of rskDynamic:
      name*: string

proc parseUserRouteString*(input: string): seq[RouteSeg] =
  var s = input.strip
  if s.len == 0 or s == "/":
    return @[]
  if s[0] == '/':
    s = s[1 .. ^1]
  if s.len > 0 and s[^1] == '/':
    s = s[0 .. ^2]
  if s.len == 0:
    return @[]
  for part in s.split('/'):
    if part.len == 0:
      raise newException(ValueError, "empty segment in route pattern")
    if part[0] == '[' and part[^1] == ']' and part.len > 2:
      let n = part[1 .. ^2].strip
      if n.len == 0:
        raise newException(ValueError, "empty dynamic segment in route pattern")
      result.add RouteSeg(kind: rskDynamic, name: n)
    else:
      if '[' in part or ']' in part:
        raise newException(ValueError, "invalid segment (use /[name] for params): " & part)
      result.add RouteSeg(kind: rskStatic, text: part)

proc internalPathFromSegs*(segs: seq[RouteSeg]): string =
  if segs.len == 0:
    return "/"
  var parts: seq[string] = @[]
  for s in segs:
    case s.kind
    of rskStatic:
      parts.add(s.text)
    of rskDynamic:
      parts.add(s.name)
  return "/" & parts.join("/")

proc paramNamesInOrder*(segs: seq[RouteSeg]): seq[string] =
  for s in segs:
    if s.kind == rskDynamic:
      result.add s.name
