# MulleUIGame

#### 🛸 The game-facing layer of MulleUI

MulleUIGame combines MulleUIOS and MulleGraphicsImage for games. It provides
the window/image glue that lets games use screenshots and image conversion
without linking the widget layer.


## mulle-sde

This is a [mulle-sde](//github.com/mulle-sde) project. mulle-sde combines
recursive package management with cross-platform builds via **cmake**:

| Action  | Command                               | Description               |
|---------|---------------------------------------|---------------------------|
| Build   | `mulle-sde craft [--release/--debug]` | Builds into local `kitchen` folder |
| Add     | `mulle-sde dependency add --objc --github MulleUI MulleUIGame` | Add MulleUIGame to another mulle-sde project as a dependency |
| Install | `mulle-sde install --prefix /usr/local https://github.com/MulleUI/MulleUIGame.git` | Like `make install` |


### Manual Installation


Install the requirements:

| Requirements                                                  | Description                    |
|---------------------------------------------------------------|--------------------------------|
| [MulleUIOS](//github.com/MulleUI/MulleUIOS)                   | Window and graphics backends   |
| [MulleGraphicsImage](//github.com/MulleUI/MulleGraphicsImage) | Image conversion for graphics  |


Install into `/usr/local`:

``` sh
cmake -B build \
      -DCMAKE_INSTALL_PREFIX=/usr/local \
      -DCMAKE_PREFIX_PATH=/usr/local \
      -DCMAKE_BUILD_TYPE=Release &&
cmake --build build --config Release &&
cmake --install build --config Release
```
