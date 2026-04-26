import std/os
import ../../dev/hotreload

proc runDevCommand*(
  projectDir = ".",
  routesDir = "routes",
  outFile = ".karaxkit/generated_routes.nim",
  intervalMs = 500,
  once = false,
  maxTicks = 0
): int =
  let projectRoot = absolutePath(projectDir)

  let options = DevOptions(
    projectDir: projectRoot,
    routesDir: projectRoot / routesDir,
    manifestOut: projectRoot / outFile,
    intervalMs: intervalMs,
    once: once,
    maxTicks: maxTicks
  )

  runDevSession(options)
