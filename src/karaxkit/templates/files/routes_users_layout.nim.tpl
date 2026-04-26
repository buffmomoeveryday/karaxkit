import karax/[karax, karaxdsl, vdom]

proc renderLayout*(child: VNode): VNode =
  buildHtml(tdiv):
    h3:
      text "Users nested layout"
    child
