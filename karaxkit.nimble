# Package
version       = "0.1.0"
author        = "Siddhartha Khanal"
description   = "filebased router for karax"
license       = "MIT"
srcDir        = "src"
bin           = @["karaxkit"]


# Dependencies
requires "nim >= 2.2.6"
requires "cligen >= 1.9.6"
requires "zippy >= 0.10.19"
requires "ws"

