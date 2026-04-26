when defined(js):
  import karax/[karax, karaxdsl, vdom]
  import dom
  import karaxkit_routes
  include "../.karaxkit/runtime_routes.nim"

  proc appMain(): VNode =
    discard route("/")
    renderRoute(currentRoutePath())

  karaxkitSetRenderer appMain
  addEventListener(window, "hashchange", proc (_: Event) = redraw())
else:
  when isMainModule:
    echo "Use: nim js src/{{packageName}}.nim"
