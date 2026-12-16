# Leaf

**Work in progress.** Leaf is a small, local-only DOCX viewer for macOS. Pick or drag in a `.docx` file and it renders inside a native Mac app; the document is processed in memory and is never uploaded.

## Build and run the Mac app

Requires macOS 14+, Swift 5.10+ and Node.js 22.12 or later.

```bash
npm ci
./script/build_and_run.sh
```

This rebuilds the browser-local reader, compiles the SwiftUI shell, packages `outputs/Leaf.app`, and launches it.

## Run only the web version

You need a current version of Node.js installed.

```bash
npm install
npm run dev
```

Then open [http://127.0.0.1:4173](http://127.0.0.1:4173). Leaf follows your Mac's light or dark appearance automatically.

## Verify

```bash
npm test
npm run build
swift build
```

These commands check the file guardrails, browser bundle, and native Swift shell.

## Scope

- DOCX files only (up to 50 MB)
- Viewing only; Leaf does not edit or save documents
- Complex Word layout may be simplified into a clean reading layout
- Password-protected or damaged files cannot be opened
