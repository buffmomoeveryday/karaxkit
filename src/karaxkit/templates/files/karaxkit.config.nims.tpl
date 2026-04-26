import std/os
switch("path", thisDir())
switch("path", thisDir() / ".karaxkit")
when withDir(thisDir(), system.fileExists("nimble.paths")):
  include "nimble.paths"
