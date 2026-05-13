const fs = require('fs');
const http = require('http');
const path = require('path');
const url = require('url');

const PORT = Number(process.env.MONACO_PORT || 6070);
const ROOT = path.resolve(process.env.MONACO_ROOT || '/home/dockeruser/project');
const STATIC_ROOT = '/opt/monaco-web';

const contentTypes = {
  '.css': 'text/css; charset=utf-8',
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.map': 'application/json; charset=utf-8',
  '.ttf': 'font/ttf',
  '.wasm': 'application/wasm',
};

function send(res, status, body, type = 'application/json; charset=utf-8') {
  res.writeHead(status, {
    'Content-Type': type,
    'Cache-Control': 'no-store',
  });
  res.end(body);
}

function sendJson(res, status, payload) {
  send(res, status, JSON.stringify(payload), 'application/json; charset=utf-8');
}

function safePath(requestPath = '') {
  const normalized = path.resolve(ROOT, requestPath.replace(/^[/\\]+/, ''));
  if (normalized !== ROOT && !normalized.startsWith(ROOT + path.sep)) {
    throw new Error('Path escapes editor root');
  }
  return normalized;
}

function relativePath(absolutePath) {
  const relative = path.relative(ROOT, absolutePath);
  return relative ? relative.split(path.sep).join('/') : '';
}

function cleanName(name = '') {
  const trimmed = String(name).trim();
  if (!trimmed || trimmed.includes('/') || trimmed.includes('\\')) {
    throw new Error('Use a simple file or folder name');
  }
  if (trimmed === '.' || trimmed === '..') {
    throw new Error('Invalid name');
  }
  return trimmed;
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let body = '';
    req.setEncoding('utf8');
    req.on('data', (chunk) => {
      body += chunk;
      if (body.length > 10 * 1024 * 1024) {
        reject(new Error('Request body too large'));
        req.destroy();
      }
    });
    req.on('end', () => resolve(body));
    req.on('error', reject);
  });
}

async function handleApi(req, res, parsed) {
  try {
    if (parsed.pathname === '/api/tree' && req.method === 'GET') {
      const dir = safePath(parsed.query.path || '');
      const stat = await fs.promises.stat(dir);
      if (!stat.isDirectory()) {
        return sendJson(res, 400, { error: 'Path is not a directory' });
      }

      const entries = await fs.promises.readdir(dir, { withFileTypes: true });
      const visible = entries
        .filter((entry) => !entry.name.startsWith('.git'))
        .map((entry) => ({
          name: entry.name,
          path: relativePath(path.join(dir, entry.name)),
          type: entry.isDirectory() ? 'directory' : 'file',
        }))
        .sort((a, b) => {
          if (a.type !== b.type) return a.type === 'directory' ? -1 : 1;
          return a.name.localeCompare(b.name);
        });

      return sendJson(res, 200, {
        root: ROOT,
        path: relativePath(dir),
        entries: visible,
      });
    }

    if (parsed.pathname === '/api/file' && req.method === 'GET') {
      const file = safePath(parsed.query.path || '');
      const stat = await fs.promises.stat(file);
      if (!stat.isFile()) {
        return sendJson(res, 400, { error: 'Path is not a file' });
      }
      if (stat.size > 5 * 1024 * 1024) {
        return sendJson(res, 413, { error: 'File is larger than 5 MB' });
      }
      const content = await fs.promises.readFile(file, 'utf8');
      return sendJson(res, 200, {
        path: relativePath(file),
        content,
        mtimeMs: stat.mtimeMs,
      });
    }

    if (parsed.pathname === '/api/file' && req.method === 'PUT') {
      const body = JSON.parse(await readBody(req));
      const file = safePath(body.path || '');
      await fs.promises.mkdir(path.dirname(file), { recursive: true });
      await fs.promises.writeFile(file, body.content || '', 'utf8');
      const stat = await fs.promises.stat(file);
      return sendJson(res, 200, {
        ok: true,
        path: relativePath(file),
        mtimeMs: stat.mtimeMs,
      });
    }

    if (parsed.pathname === '/api/create' && req.method === 'POST') {
      const body = JSON.parse(await readBody(req));
      const dir = safePath(body.dir || '');
      const name = cleanName(body.name);
      const target = safePath(path.join(relativePath(dir), name));
      const kind = body.type === 'directory' ? 'directory' : 'file';

      await fs.promises.mkdir(dir, { recursive: true });
      if (kind === 'directory') {
        await fs.promises.mkdir(target);
      } else {
        const handle = await fs.promises.open(target, 'wx');
        await handle.close();
      }

      return sendJson(res, 201, {
        ok: true,
        type: kind,
        path: relativePath(target),
      });
    }

    return sendJson(res, 404, { error: 'Unknown API route' });
  } catch (error) {
    return sendJson(res, 500, { error: error.message });
  }
}

async function serveStatic(req, res, parsed) {
  const requestPath = parsed.pathname === '/' ? '/index.html' : parsed.pathname;
  const absolutePath = path.resolve(STATIC_ROOT, requestPath.replace(/^[/\\]+/, ''));
  if (absolutePath !== STATIC_ROOT && !absolutePath.startsWith(STATIC_ROOT + path.sep)) {
    return send(res, 403, 'Forbidden', 'text/plain; charset=utf-8');
  }

  try {
    const stat = await fs.promises.stat(absolutePath);
    if (!stat.isFile()) {
      return send(res, 404, 'Not found', 'text/plain; charset=utf-8');
    }
    const ext = path.extname(absolutePath);
    res.writeHead(200, {
      'Content-Type': contentTypes[ext] || 'application/octet-stream',
    });
    fs.createReadStream(absolutePath).pipe(res);
  } catch (_error) {
    send(res, 404, 'Not found', 'text/plain; charset=utf-8');
  }
}

const server = http.createServer((req, res) => {
  const parsed = url.parse(req.url, true);
  if (parsed.pathname.startsWith('/api/')) {
    handleApi(req, res, parsed);
  } else {
    serveStatic(req, res, parsed);
  }
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`Monaco editor serving ${ROOT} on port ${PORT}`);
});
