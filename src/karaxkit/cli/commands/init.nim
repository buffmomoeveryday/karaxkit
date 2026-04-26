import std/[os, strutils]
import ../../templates/defaults

proc writeFileIfMissing(path, contents: string) =
  if fileExists(path):
    return
  createDir(parentDir(path))
  writeFile(path, contents)

proc toPackageName(value: string): string =
  var normalized = value.toLowerAscii()
  normalized = normalized.multiReplace(
    (" ", "_"),
    ("-", "_"),
    (".", "_")
  )

  for ch in normalized:
    if ch in {'a'..'z'} or ch in {'0'..'9'} or ch == '_':
      result.add(ch)
    else:
      result.add('_')

  while "__" in result:
    result = result.replace("__", "_")
  result = result.strip(chars = {'_'})

  if result.len == 0:
    result = "app"
  elif result[0] in {'0'..'9'}:
    result = "app_" & result

proc runInitCommand*(outDir = ".", name = ""): int =
  let target = absolutePath(outDir)
  let appName = if name.len == 0: target.lastPathPart else: name
  let packageName = toPackageName(appName)
  createDir(target)

  writeFileIfMissing(target / (packageName & ".nimble"), nimbleTemplate(appName, packageName))
  writeFileIfMissing(target / ("src/" & packageName & ".nim"), mainTemplate(appName, packageName))
  writeFileIfMissing(target / "routes/index.nim", routeIndexTemplate())
  writeFileIfMissing(target / "routes/_layout.nim", globalLayoutTemplate())
  writeFileIfMissing(target / "routes/users/[id].nim", dynamicUserTemplate())
  writeFileIfMissing(target / "routes/users/_layout.nim", nestedUserLayoutTemplate())
  writeFileIfMissing(target / "config.nims", configTemplate())
  writeFileIfMissing(target / "styles/app.css", tailwindCssTemplate())
  writeFileIfMissing(target / "tailwind.config.js", tailwindConfigTemplate())

  stdout.writeLine("Initialized Karax Kit app in: " & target)
  0
