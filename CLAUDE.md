# Claude Code guidance

Read [`AGENTS.md`](AGENTS.md) before changing this repository. It is the canonical guide for project structure, toolchain selection, tests, packaging, contribution rules and secret handling.

Key entry points:

- Full local gate: `PowerShell -ExecutionPolicy Bypass -File .\tool\local_ci.ps1`
- Local packages: `PowerShell -ExecutionPolicy Bypass -File .\tool\build_local_release.ps1`
- Build, release, pending features and known issues: [`docs/HANDOVER.md`](docs/HANDOVER.md) (single maintained doc for the custom branch)

Use the repository wrapper in `tool/flutterw.ps1`, preserve `pubspec.lock`, and keep credentials and signing material outside Git.
