import ./commands/[build, dev, init, routes, serve]

proc init*(
  outDir = ".",
  name = ""
): int =
  runInitCommand(outDir = outDir, name = name)

proc dev*(
  projectDir = ".",
  routesDir = "routes",
  outFile = ".karaxkit/generated_routes.nim",
  intervalMs = 500,
  once = false,
  maxTicks = 0
): int =
  runDevCommand(
    projectDir = projectDir,
    routesDir = routesDir,
    outFile = outFile,
    intervalMs = intervalMs,
    once = once,
    maxTicks = maxTicks
  )

proc build*(
  projectDir = ".",
  routesDir = "routes",
  outFile = ".karaxkit/generated_routes.nim",
  codegenOnly = false,
  skipTailwind = false
): int =
  runBuildCommand(
    projectDir = projectDir,
    routesDir = routesDir,
    outFile = outFile,
    codegenOnly = codegenOnly,
    skipTailwind = skipTailwind
  )

proc routes*(routesDir = "routes"): int =
  runRoutesCommand(routesDir = routesDir)

proc serve*(
  projectDir = ".",
  outDir = "build",
  port = 8080,
  host = "127.0.0.1",
  skipTailwind = false
): int =
  runServeCommand(
    projectDir = projectDir,
    outDir = outDir,
    port = port,
    host = host,
    skipTailwind = skipTailwind
  )
