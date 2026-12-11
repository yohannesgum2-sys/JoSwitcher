'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const project = path.resolve(__dirname, '..');
const dist = path.join(project, 'dist');
fs.mkdirSync(dist, { recursive: true });
const result = spawnSync(process.execPath, [
  require.resolve('@vscode/vsce/vsce'), 'package', '--allow-missing-repository',
  '--out', path.join(dist, 'JoSwitcher-VSCode.vsix'),
], { cwd: project, stdio: 'inherit' });
if (result.error) throw result.error;
process.exitCode = result.status === null ? 1 : result.status;
