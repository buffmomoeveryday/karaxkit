import std/[os, osproc]
import ../../generator/[emitter, runtime_emitter, route_handler_emitter, scanner]
import ../../dev/tailwind

proc runBuildCommand*(
  projectDir = ".",
  routesDir = "routes",
  outFile = ".karaxkit/generated_routes.nim",
  codegenOnly = false,
  skipTailwind = false
): int =
  let projectRoot = absolutePath(projectDir)
  let routesPath = projectRoot / routesDir
  let manifestPath = projectRoot / outFile
  let runtimePath = parentDir(manifestPath) / "runtime_routes.nim"
  let routeHandlerPath = parentDir(manifestPath) / "karaxkit_routes.nim"

  if not dirExists(routesPath):
    stderr.writeLine("Routes directory does not exist: " & routesPath)
    return 1

  let scanned = scanRoutes(routesPath)
  writeManifest(scanned, manifestPath)
  writeRuntimeModule(scanned, routesPath, runtimePath)
  writeRouteHandlerModule(scanned, routeHandlerPath)
  stdout.writeLine("Generated route manifest: " & manifestPath)
  stdout.writeLine("Generated runtime routes: " & runtimePath)
  stdout.writeLine("Generated route links: " & routeHandlerPath)
  if codegenOnly:
    return 0
  let buildResult = execCmdEx("nimble build", workingDir = projectRoot)
  if buildResult.output.len > 0:
    stdout.write(buildResult.output)
  if buildResult.exitCode != 0:
    return buildResult.exitCode

  if not skipTailwind and tailwindEnabled(projectRoot):
    let twCode = runTailwind(projectRoot, watch = false, minify = true)
    if twCode != 0:
      stderr.writeLine("tailwindcss failed with exit code " & $twCode)
      return twCode
    stdout.writeLine("Generated stylesheet: " & (projectRoot / TailwindDefaultOutRel))
  0
