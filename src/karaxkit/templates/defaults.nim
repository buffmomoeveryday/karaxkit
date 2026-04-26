import std/strutils

const
  mainTpl = staticRead("files/main.nim.tpl")
  nimbleTpl = staticRead("files/project.nimble.tpl")
  indexTpl = staticRead("files/routes_index.nim.tpl")
  globalLayoutTpl = staticRead("files/routes_layout.nim.tpl")
  nestedLayoutTpl = staticRead("files/routes_users_layout.nim.tpl")
  dynamicUserTpl = staticRead("files/routes_users_id.nim.tpl")
  configTpl = staticRead("files/karaxkit.config.nims.tpl")
  tailwindConfigTpl = staticRead("files/tailwind.config.js.tpl")
  tailwindCssTpl = staticRead("files/styles_app.css.tpl")

proc mainTemplate*(appName, packageName: string): string =
  mainTpl
    .replace("{{appName}}", appName)
    .replace("{{packageName}}", packageName)

proc nimbleTemplate*(appName, packageName: string): string =
  nimbleTpl
    .replace("{{appName}}", appName)
    .replace("{{packageName}}", packageName)

proc routeIndexTemplate*(): string =
  indexTpl

proc globalLayoutTemplate*(): string =
  globalLayoutTpl

proc nestedUserLayoutTemplate*(): string =
  nestedLayoutTpl

proc dynamicUserTemplate*(): string =
  dynamicUserTpl

proc configTemplate*(): string =
  configTpl

proc tailwindConfigTemplate*(): string =
  tailwindConfigTpl

proc tailwindCssTemplate*(): string =
  tailwindCssTpl
