import std/[sets, tables]
import ./types

type
  LayoutRenderer* = proc(content: string): string {.gcsafe.}
  LayoutRegistry* = Table[string, LayoutRenderer]

proc resolveLayoutOrder*(globalLayout: string, route: RouteRecord): seq[string] =
  var seen = initHashSet[string]()
  if globalLayout.len > 0:
    seen.incl(globalLayout)
    result.add(globalLayout)

  for layout in route.layoutChain:
    if layout.len == 0 or seen.contains(layout):
      continue
    seen.incl(layout)
    result.add(layout)

proc applyLayouts*(
  layoutOrder: seq[string],
  registry: LayoutRegistry,
  leafContent: string
): string =
  result = leafContent
  if layoutOrder.len == 0:
    return result

  for idx in countdown(layoutOrder.high, 0):
    let key = layoutOrder[idx]
    if registry.hasKey(key):
      result = registry[key](result)
