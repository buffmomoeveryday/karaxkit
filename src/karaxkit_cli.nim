import cligen
import karaxkit/cli/main

when isMainModule:
  dispatchMulti([init], [dev], [build], [routes], [serve])
