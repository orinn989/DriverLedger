import { readFile, readdir, writeFile } from 'node:fs/promises';
import { createHash } from 'node:crypto';
import path from 'node:path';

const base = process.env.BASE_PATH || '/';
const files = [];
for (const name of (await readdir('dist', { recursive: true })).sort()) {
  if (!path.extname(name) || name === 'deployment.json') continue;
  const bytes = await readFile(path.join('dist', name));
  files.push({
    path: name.replaceAll('\\', '/'),
    sha256: createHash('sha256').update(bytes).digest('hex'),
    size: bytes.length,
  });
}
const content = base + '\n' + files.map((f) => `${f.path}\0${f.sha256}\0${f.size}\n`).join('');
await writeFile(
  'dist/deployment.json',
  JSON.stringify(
    {
      schema: 1,
      base,
      release: createHash('sha256').update(content).digest('hex'),
      revision: process.env.GITHUB_SHA || 'local',
      files,
    },
    null,
    2,
  ),
);
