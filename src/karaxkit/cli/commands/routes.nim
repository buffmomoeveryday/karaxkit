import std/[os, strutils]
import ../../generator/scanner

proc runRoutesCommand*(routesDir = "routes"): int =
  let routesPath = absolutePath(routesDir)
  if not dirExists(routesPath):
    stderr.writeLine("Routes directory does not exist: " & routesPath)
    return 1

  let scanned = scanRoutes(routesPath)
  stdout.writeLine("Global layout: " & (if scanned.globalLayout.len == 0: "<none>" else: scanned.globalLayout))
  for route in scanned.routes:
    let params = if route.paramNames.len == 0: "-" else: route.paramNames.join(",")
    stdout.writeLine(route.routePath & " => " & route.sourceFile & " params=[" & params & "]")
  0
