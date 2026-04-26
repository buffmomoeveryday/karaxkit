import std/[os, strutils]
import ../types

proc quote*(value: string): string =
  "\"" & value.replace("\\", "\\\\").replace("\"", "\\\"") & "\""

proc emitSegment(segment: RouteSegment): string =
  let kind = if segment.kind == skDynamic: "skDynamic" else: "skStatic"
  "RouteSegment(kind: " & kind & ", value: " & quote(segment.value) & ")"

proc emitSeq*(values: seq[string]): string =
  if values.len == 0:
    return "@[]"
  var chunks: seq[string] = @[]
  for item in values:
    chunks.add(quote(item))
  "@[" & chunks.join(", ") & "]"

proc emitSegments(segments: seq[RouteSegment]): string =
  if segments.len == 0:
    return "@[]"
  var chunks: seq[string] = @[]
  for segment in segments:
    chunks.add(emitSegment(segment))
  "@[" & chunks.join(", ") & "]"

proc emitRoute(route: RouteRecord): string =
  "RouteRecord(" &
    "routePath: " & quote(route.routePath) & ", " &
    "sourceFile: " & quote(route.sourceFile) & ", " &
    "moduleName: " & quote(route.moduleName) & ", " &
    "segments: " & emitSegments(route.segments) & ", " &
    "paramNames: " & emitSeq(route.paramNames) & ", " &
    "layoutChain: " & emitSeq(route.layoutChain) &
  ")"

proc emitManifest*(project: ScannedProject): string =
  var routes: seq[string] = @[]
  for route in project.routes:
    routes.add("    " & emitRoute(route))

  let routeBody =
    if routes.len == 0: "  @[]"
    else: "  @[\n" & routes.join(",\n") & "\n  ]"

  result = "type\n" &
    "  SegmentKind* = enum\n" &
    "    skStatic,\n" &
    "    skDynamic\n\n" &
    "  RouteSegment* = object\n" &
    "    kind*: SegmentKind\n" &
    "    value*: string\n\n" &
    "  RouteRecord* = object\n" &
    "    routePath*: string\n" &
    "    sourceFile*: string\n" &
    "    moduleName*: string\n" &
    "    segments*: seq[RouteSegment]\n" &
    "    paramNames*: seq[string]\n" &
    "    layoutChain*: seq[string]\n\n" &
    "const globalLayout* = " & quote(project.globalLayout) & "\n\n" &
    "proc generatedRoutes*(): seq[RouteRecord] =\n" &
    routeBody & "\n"

proc writeManifest*(project: ScannedProject, outputPath: string) =
  createDir(parentDir(outputPath))
  writeFile(outputPath, emitManifest(project))