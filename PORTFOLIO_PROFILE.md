# Portfolio Profile — Falak Logic Builder

## One-line description

Built a React and Node.js developer tool for inspecting ERP screen metadata, previewing generation commands, and streaming safe local automation output.

## Resume-ready bullets

- Built a React/Vite developer tool for exploring ERP modules, screens, fields, operations, and Swagger/OpenAPI metadata.
- Implemented a local Express runner with explicit command-shape validation, dry-run support, backup flags, and streamed execution logs.
- Designed metadata-driven workflows that let developers inspect and edit screen definitions before generating artifacts.
- Documented the security boundary between browser UI and privileged local automation, including localhost-only usage and environment-provided secrets.

## Skills evidenced by the project

| Skill | Evidence | Strength |
| --- | --- | --- |
| React and TypeScript | Modular control panel and metadata-oriented components | Strong |
| Node.js automation | Express runner and local process orchestration | Strong |
| Developer tooling | Screen generation, previews, metadata inspection, and logs | Strong |
| API and schema work | Swagger/OpenAPI metadata and JSON workflows | Moderate to strong |
| Secure command execution | Allow-listing and dry-run concepts | Moderate; requires continued hardening |
| Production service security | Not demonstrated; runner is intentionally local-only | Do not overclaim |

## Interview topics

Be prepared to explain why arbitrary shell execution is dangerous, how command allow-listing reduces risk, why a local runner should not be internet-facing, how SSE handles long-running output, how metadata changes are persisted, and how you would redesign the system around a sandboxed job worker for multiple users.

## Honest positioning

Present this project as **developer tooling and ERP automation infrastructure**, not as a public automation service. Its strongest value is the combination of metadata-driven UI, local process orchestration, and explicit security boundaries.
