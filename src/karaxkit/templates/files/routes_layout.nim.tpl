import karax/[karax, karaxdsl, vdom]

proc renderLayout*(child: VNode): VNode =
  buildHtml(tdiv):
    nav:
      text "Global layout"
    child
