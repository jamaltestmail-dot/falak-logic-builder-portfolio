# Security Policy

Falak Logic Builder includes a local runner that can execute a constrained shell command on the host machine. Treat it as privileged developer tooling, not as a deployable public web service.

## Safe-use rules

- Bind the runner to localhost only.
- Require `CREATE_SCREEN_SECRET` from the environment; never use a committed or default secret.
- Review generated commands and prefer `--dry-run` before modifying files.
- Keep the runner behind a local firewall and never expose it through a public reverse proxy.
- Do not place credentials, private paths, customer metadata, or generated production files in this repository.
- Keep generated backups and metadata outside the public repository unless they are synthetic.
- Keep CORS limited to the local development origins required by the UI.

## Production limitations

This tool is not a production multi-user service. A shared deployment would require process isolation, an authenticated job queue, a strict filesystem sandbox, audit logging, rate limiting, CSRF protection, and a dedicated worker identity with minimal permissions.
