# Falak Logic Builder

**Falak Logic Builder** is a local developer tool for exploring ERP screen metadata, editing field definitions, reviewing operations, and generating screen artifacts from structured inputs. It combines a React/Vite control interface with a Node.js runner that can invoke a narrowly validated screen-generation script.

> This public repository is a sanitized portfolio version. The runner is designed for trusted local development only and must never be exposed as a public internet service.

## Problem and value

ERP screen generation often requires repetitive editing of metadata, fields, operations, and API descriptions. This tool provides a visual workflow for inspecting and editing screen definitions, previewing generated commands, and streaming local execution output while keeping the generation step explicit.

## Demonstrated capabilities

- React/Vite interface for modules, screens, fields, settings, and operations.
- Metadata inspection and local persistence for screen configuration.
- Swagger/OpenAPI-aware screen exploration.
- Command preview and dry-run support before generation.
- A constrained runner that accepts only the expected screen-generation command shape.
- Server-Sent Events for streaming execution logs in the runner implementation.
- Local backup, clean, and generation workflow options.

## Architecture

```text
React/Vite control panel
        |
        v
Local runner API
        |
        v
Validated create_screen.sh invocation
        |
        v
Generated ERP screen artifacts and metadata
```

The runner is an automation boundary and therefore must be treated as privileged local infrastructure. It should be bound to localhost, protected by a strong environment-provided secret, and used only after reviewing the generated command.

## Technology stack

| Area | Technologies |
| --- | --- |
| Frontend | React, TypeScript, Vite |
| Local service | Node.js, Express, Server-Sent Events |
| Metadata | JSON, Swagger/OpenAPI descriptions, localStorage-backed settings |
| Generation | Bash script with explicit argument validation |
| Verification | Vite production build and round-trip script |

## Running locally

Install dependencies and build the interface:

```bash
npm install
npm run build
```

The generation runner requires a trusted local environment and a secret supplied through the shell. Do not use a default or committed secret:

```bash
export CREATE_SCREEN_SECRET="use-a-long-random-local-secret"
npm run start-runner
```

Before executing any generated command, review the command preview and prefer a dry run. Do not expose the runner through a public hostname, reverse proxy, or permissive CORS configuration.

## Engineering decisions worth discussing

The strongest interview topics are command allow-listing, why a local runner is separated from the browser UI, how metadata is persisted, how dry-run and backup flags reduce operational risk, how SSE streams long-running output, and what additional isolation would be required for a shared or production environment.

## Security boundary

The runner can execute shell scripts on the local machine. This is fundamentally different from ordinary frontend functionality. The public copy intentionally documents the runner as local-only. See [`SECURITY.md`](SECURITY.md) for the threat model and safe-use rules.

## Portfolio positioning

This project is suitable for **Full-Stack Developer**, **Developer Tools Engineer**, **Backend/Automation Engineer**, or **ERP Integration Developer** applications. Its strongest evidence is in developer tooling, metadata-driven workflows, command validation, and local automation safety.
