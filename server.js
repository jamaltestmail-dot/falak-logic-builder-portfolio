const express = require('express');
const cors = require('cors');
const bodyParser = require('body-parser');
const { spawn } = require('child_process');
const crypto = require('crypto');
const path = require('path');

const app = express();
const ALLOWED_ORIGINS = new Set(['http://localhost:5173', 'http://127.0.0.1:5173']);
app.use(cors({ origin: (origin, callback) => {
  if (!origin || ALLOWED_ORIGINS.has(origin)) return callback(null, true);
  return callback(new Error('Origin not allowed'));
} }));
app.use(bodyParser.json());

const SECRET = process.env.CREATE_SCREEN_SECRET;
if (!SECRET || SECRET.length < 16) {
  console.error('CREATE_SCREEN_SECRET must be set to a random value of at least 16 characters.');
  process.exit(1);
}
const PORT = process.env.PORT || 3001;

// runs store: id -> { child, buffers: [], cmd, status }
const runs = new Map();

function genId() {
  return crypto.randomBytes(8).toString('hex');
}

app.get('/', (req, res) => {
  res.send('Screen Generator Runner - POST /run with JSON { token, app, module, screen, type, dryRun, backup, clean }');
});

app.post('/run', (req, res) => {
  const { token, app: appName, module, screen, type, dryRun, backup, clean } = req.body || {};
  if (token !== SECRET) {
    return res.status(401).json({ error: 'invalid token' });
  }

  const id = genId();
  const cmd = ['./create_screen.sh', appName || 'hr', module || 'SELF_SERVICES_SYSTEM', screen || 'CANCEL_LEAVE_REQUEST', '--type', type || 'both', '--swagger', './swagger.json'];
  if (dryRun) cmd.push('--dry-run');
  if (backup) cmd.push('--backup');
  if (clean) cmd.push('--clean');

  // Resolve script path relative to server.js
  const scriptPath = path.resolve(process.cwd(), './create_screen.sh');
  cmd[0] = scriptPath;

  if (dryRun) {
    runs.set(id, { child: null, buffers: [`DRY-RUN: ${cmd.join(' ')}`], cmd: cmd.join(' '), status: 'dry' });
    return res.json({ id, dryRun: true, cmd: cmd.join(' ') });
  }

  try {
    const child = spawn(cmd[0], cmd.slice(1), { cwd: process.cwd(), env: process.env });
    runs.set(id, { child, buffers: [], cmd: cmd.join(' '), status: 'running' });

    child.stdout.on('data', (chunk) => {
      const line = chunk.toString();
      const run = runs.get(id);
      if (run) run.buffers.push({ type: 'stdout', text: line });
    });

    child.stderr.on('data', (chunk) => {
      const line = chunk.toString();
      const run = runs.get(id);
      if (run) run.buffers.push({ type: 'stderr', text: line });
    });

    child.on('close', (code) => {
      const run = runs.get(id);
      if (run) {
        run.status = 'done';
        run.exitCode = code;
        run.buffers.push({ type: 'done', text: `PROCESS_EXIT ${code}` });
      }
    });

    return res.json({ id, cmd: cmd.join(' ') });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// SSE for logs
app.get('/events/:id', (req, res) => {
  const token = req.query.token;
  if (token !== SECRET) return res.status(401).end('invalid token');

  const id = req.params.id;
  const run = runs.get(id);
  if (!run) return res.status(404).end('run not found');

  // Headers for SSE
  res.setHeader('Content-Type', 'text/event-stream');
  res.setHeader('Cache-Control', 'no-cache');
  res.setHeader('Connection', 'keep-alive');
  res.flushHeaders && res.flushHeaders();

  // send existing buffers first
  (run.buffers || []).forEach(entry => {
    const payload = typeof entry === 'string' ? entry : JSON.stringify(entry);
    res.write(`data: ${payload}\n\n`);
  });

  // subscribe to future buffers via polling
  let sent = (run.buffers || []).length;

  const interval = setInterval(() => {
    const r = runs.get(id);
    if (!r) return;
    const buf = r.buffers || [];
    while (sent < buf.length) {
      const entry = buf[sent++];
      const payload = typeof entry === 'string' ? entry : JSON.stringify(entry);
      res.write(`data: ${payload}\n\n`);
    }
    if (r.status === 'done') {
      clearInterval(interval);
      res.write(`event: done\ndata: ${JSON.stringify({ exitCode: r.exitCode })}\n\n`);
      try { res.end(); } catch (e) {}
    }
  }, 250);

  req.on('close', () => {
    clearInterval(interval);
  });
});

app.post('/kill/:id', (req, res) => {
  const token = req.body?.token || req.query?.token;
  if (token !== SECRET) return res.status(401).json({ error: 'invalid token' });
  const id = req.params.id;
  const run = runs.get(id);
  if (!run) return res.status(404).json({ error: 'run not found' });
  if (!run.child) return res.status(400).json({ error: 'no running process' });
  try {
    run.child.kill('SIGTERM');
    run.status = 'killed';
    run.buffers.push({ type: 'info', text: 'Process killed by user' });
    return res.json({ ok: true });
  } catch (e) {
    return res.status(500).json({ error: String(e) });
  }
});

app.listen(PORT, () => {
  console.log(`Screen Generator Runner listening on http://localhost:${PORT}`);
});
