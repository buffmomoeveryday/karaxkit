## Tailwind CSS integration for Karax Kit.
##
## Downloads the official Tailwind standalone binary into
## `<projectDir>/.karaxkit/bin/` and invokes it to produce the app's CSS.
## Tailwind is auto-activated when a recognised input file exists under the
## project (see `findInputCss`), so consumers opt in simply by having the file.

import std/[os, osproc, strutils]

const
  TailwindVersion* = "v3.4.17"
  TailwindDefaultOutRel* = "build/styles.css"

proc tailwindAssetName*(): string =
  when defined(windows):
    when hostCPU == "arm64":
      result = "tailwindcss-windows-arm64.exe"
    else:
      result = "tailwindcss-windows-x64.exe"
  elif defined(macosx):
    when hostCPU == "arm64":
      result = "tailwindcss-macos-arm64"
    else:
      result = "tailwindcss-macos-x64"
  else:
    when hostCPU == "arm64":
      result = "tailwindcss-linux-arm64"
    else:
      result = "tailwindcss-linux-x64"

proc tailwindBinaryPath*(projectDir: string): string =
  projectDir / ".karaxkit" / "bin" / tailwindAssetName()

proc tailwindDownloadUrl*(version = TailwindVersion): string =
  "https://github.com/tailwindlabs/tailwindcss/releases/download/" &
    version & "/" & tailwindAssetName()

proc quoteArg(s: string): string =
  when defined(windows): "\"" & s & "\""
  else: "'" & s.replace("'", "'\\''") & "'"

proc downloadTailwind(dest: string, version = TailwindVersion) =
  createDir(parentDir(dest))
  let url = tailwindDownloadUrl(version)
  stdout.writeLine("Downloading tailwindcss " & version & " -> " & dest)
  let cmd = "curl -fsSL -o " & quoteArg(dest) & " " & quoteArg(url)
  let res = execCmdEx(cmd)
  if res.exitCode != 0:
    raise newException(
      IOError,
      "Failed to download tailwindcss (exit " & $res.exitCode & "): " &
        res.output & "\nTried: " & cmd
    )
  when not defined(windows):
    var perms = getFilePermissions(dest)
    perms.incl fpUserExec
    perms.incl fpGroupExec
    perms.incl fpOthersExec
    setFilePermissions(dest, perms)

proc ensureTailwindBinary*(projectDir: string): string =
  result = tailwindBinaryPath(projectDir)
  if not fileExists(result):
    downloadTailwind(result)

proc findInputCss*(projectDir: string): string =
  for rel in [
    "styles/app.css",
    "styles/tailwind.css",
    "src/styles.css",
    "src/app.css",
  ]:
    let full = projectDir / rel
    if fileExists(full):
      return full
  result = ""

proc tailwindEnabled*(projectDir: string): bool =
  findInputCss(projectDir).len > 0

proc runTailwind*(projectDir: string, watch = false, minify = true): int =
  let input = findInputCss(projectDir)
  if input.len == 0:
    return 0

  let outCss = projectDir / TailwindDefaultOutRel
  createDir(parentDir(outCss))
  let bin = ensureTailwindBinary(projectDir)

  var args = @["-i", input, "-o", outCss]
  let cfg = projectDir / "tailwind.config.js"
  if fileExists(cfg):
    args.add "-c"
    args.add cfg
  if minify:
    args.add "--minify"
  if watch:
    args.add "--watch"

  stdout.writeLine("Running tailwindcss: " & bin)
  let p = startProcess(
    bin,
    args = args,
    workingDir = projectDir,
    options = {poStdErrToStdOut, poParentStreams}
  )
  result = waitForExit(p)
  close(p)
