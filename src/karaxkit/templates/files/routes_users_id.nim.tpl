import karax/[karax, karaxdsl, vdom]

proc page*(id: string): VNode =
  buildHtml(tdiv):
    h2:
      text "User page"
    p:
      text "Route param id = " & id
