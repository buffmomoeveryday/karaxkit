import karax/[karax, karaxdsl, vdom]

proc page*(): VNode =
  buildHtml(tdiv):
    h2:
      text "Home"
    p:
      text "Edit routes/index.nim"
