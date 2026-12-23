# Quarto Kit

Quarto Kit is the shared core of the [Atelier](https://github.com/mcanouil/quarto-atelier) and [mcanouil](https://github.com/mcanouil/quarto-mcanouil) Quarto extensions.
It holds the Lua modules, styles, scripts, Typst parts, labels and colour presets that both extensions use in their HTML, Reveal.js and Typst formats.

The core is written for these two extensions.
You're welcome to read it and borrow from it, but its interface follows what they need, and it isn't a Quarto extension that you can install with `quarto add`.

## Requirements

- Quarto 1.12.4 or later.
- [`quarto-lua-modules`](https://github.com/mcanouil/quarto-lua-modules) 2.21.1 or later, vendored beside the core, with `colour.lua`, `engine.lua`, `logging.lua`, `metadata.lua` and `string.lua`.

## Vendoring

An extension commits a copy of the core in `_extensions/<name>/_vendor/quarto-kit/`, in one flat folder.
Each release has a `manifest.yml` file, which lists every file of the core with its checksum.

1. Copy the content of `manifest.yml` under `sources:` in `_extensions/<name>/_dependencies.yml`.
2. Run `vendor.sh --sync` from `quarto-lua-modules`, at the root of the extension repository.

`vendor.sh` downloads the files, checks them, and adds the licence.
A vendored file is never edited in the extension: a change goes in this repository, then in a release.

The extension loads the core through `loader.lua`:

```lua
local loader = dofile(quarto.utils.resolve_path('_vendor/quarto-kit/loader.lua'))
local palette = loader.common('palette')
local script = loader.file('deck.js')
```

- `loader.common(name)` answers a module of the core.
- `loader.vendor(name)` answers a module of `quarto-lua-modules`.
- `loader.file(name)` answers the path of a file of the core.
- `loader.common_dir()` answers the folder of the core, for example to read its labels.

## Development

The source is in `kit/`, in one folder for each kind of file.
A release has no folders, so two files can't share a name.

The tests build the core into the flat layout of a vendored copy, then run the unit tests and compile the Typst documents from there:

```bash
tests/run.sh
```

The render checks need an extension that vendors the core.
They render the documents of `tests/render/` with it, then check them in a browser and in the PDF.
`EXTENSION_TEST_CHECKS` gives the path of the `checks` folder of `quarto-extension-test`, and `CHROME_PATH` the path of a Chromium-based browser:

```bash
tests/render.sh <repository>/_extensions/<name>
```

## Licence

[MIT](https://github.com/mcanouil/quarto-kit?tab=MIT-1-ov-file#readme).
