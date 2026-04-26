import std/[strutils, tables]
import ./types

proc splitPath(path: string): seq[string] =
  let normalized = path.strip(chars = {'/'})
  if normalized.len == 0:
    return @[]
  normalized.split('/')

proc matchRoute*(route: RouteRecord, path: string): MatchResult =
  let pathSegments = splitPath(path)
  if route.segments.len != pathSegments.len:
    return MatchResult(found: false, route: route, params: initTable[string, string]())

  var params = initTable[string, string]()
  for idx, segment in route.segments:
    let current = pathSegments[idx]
    case segment.kind
    of skStatic:
      if segment.value != current:
        return MatchResult(found: false, route: route, params: initTable[string, string]())
    of skDynamic:
      params[segment.value] = current

  MatchResult(found: true, route: route, params: params)
