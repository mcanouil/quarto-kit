# Changelog

All notable changes to this project will be documented in this file.

## Unreleased

## 0.2.0 (2027-01-01)

- fix: The "cite as" entry finds a `csl` file that Quarto 2 gives from the project root, instead of stopping the render. (#11)
- fix: `typst-pdfua.fill_title` gives a PDF book its title on Quarto 2, so a bundle that calls it no longer stops the render on a missing title. (#11)
- fix: A book chapter and each chapter of a single report list their sections on Quarto 2, where the lists were missing. (#12)
- fix: `template.block` and `template.inline` give HTML to a template on Quarto 2, where a raw HTML value is written as empty, and the deck title slide uses them. (#13)
- fix: `template.text` escapes a text value on Quarto 2, which writes it to a template as it is, so emphasis in such a value shows as plain text there. (#13)
- refactor: The core needs `quarto-lua-modules` 3.1.0 or later. (#13)

## 0.1.3 (2026-12-30)

- fix: The "cite as" entry no longer stops a render on Quarto 2 with an unsupported reader error. On a version with no citeproc, such as 2.0.55, the entry is left out with a warning. (#8)
- fix: The chapter introduction lines of a Typst report no longer stop a render on Quarto 2. (#8)
- fix: On Quarto 2, a `.terminal` block with a language no longer warns that it has none. The block stays a plain code block there. (#8)

## 0.1.2 (2026-12-24)

- fix: In forced colours, the nodes and labels of a Mermaid diagram take the system colours, so they stay readable.

## 0.1.1 (2026-12-23)

- fix: Equal objectives share one tick id, and only the first objectives block of a page shows the default duration.

## 0.1.0 (2026-12-23)

- feat: Initial release.
