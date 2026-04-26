import std/tables
import ./[types, matcher]

type
  Router* = object
    routes*: seq[RouteRecord]

proc initRouter*(routes: seq[RouteRecord]): Router =
  Router(routes: routes)

proc resolve*(router: Router, path: string): MatchResult =
  for route in router.routes:
    let routeResult = matchRoute(route, path)
    if routeResult.found:
      return routeResult
  MatchResult(found: false, params: initTable[string, string]())
