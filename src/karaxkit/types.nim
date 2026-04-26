import std/tables

type
  SegmentKind* = enum
    skStatic,
    skDynamic

  RouteSegment* = object
    kind*: SegmentKind
    value*: string

  RouteRecord* = object
    routePath*: string
    sourceFile*: string
    moduleName*: string
    segments*: seq[RouteSegment]
    paramNames*: seq[string]
    layoutChain*: seq[string]

  MatchResult* = object
    found*: bool
    route*: RouteRecord
    params*: Table[string, string]

  ScannedProject* = object
    routes*: seq[RouteRecord]
    globalLayout*: string
