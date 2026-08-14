Local runner for Screen Generator UI

This project includes a small, intentionally-restricted local runner that allows the preview UI (`poe-preview.html`) to request execution of the `create_screen.sh` script via HTTP.

Why this exists
- Browsers cannot run shell commands directly. The preview UI posts a command to this local runner which validates and executes it in a child process.
- The runner purposely restricts allowed commands to avoid becoming an open command execution service.

How to run
1. Install dependencies (one-time):

```bash
npm install
```

2. Start the runner:

```bash
npm run start-runner
# or
node local-runner.js
```

3. Keep it running on your machine. In the preview UI, enable "حاول التنفيذ عبر \"localhost runner\"" and press Run or Generate — the UI will POST your allowed command to http://localhost:3000/run and show the result in the progress log.

Security notes
- The runner only allows commands that match the pattern `./create_screen.sh <app> <module> <screen> <type> [--dry-run] [--backup] [--clean]` where tokens are alphanumeric/underscore/dash/dot.
- Do not run this runner on a public network or expose the port. It is intended for local development only.

If you want the runner to accept additional safe commands, edit `local-runner.js` and add explicit allowances.
