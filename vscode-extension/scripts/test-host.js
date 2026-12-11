'use strict';

const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const project = path.resolve(__dirname, '..');
const temporary = fs.mkdtempSync(path.join(process.env.KEYSWITCHER_TEST_TEMP || os.tmpdir(), 'keyswitcher-vscode-'));
const userData = path.join(temporary, 'user-data');
const resultPath = path.join(temporary, 'result.json');
fs.mkdirSync(path.join(userData, 'User'), { recursive: true });
fs.writeFileSync(path.join(userData, 'User', 'settings.json'), JSON.stringify({
  'update.mode': 'none',
  'telemetry.telemetryLevel': 'off',
  'workbench.startupEditor': 'none',
}));

try {
  const args = [
    `--extensionDevelopmentPath=${project}`,
    `--extensionTestsPath=${path.join(project, 'tests', 'host.js')}`,
    `--user-data-dir=${userData}`,
    `--extensions-dir=${path.join(temporary, 'extensions')}`,
    '--disable-workspace-trust', '--skip-welcome', '--skip-release-notes', '--new-window', '--wait',
  ];
  const options = {
    encoding: /** @type {const} */ ('utf8'),
    timeout: 90000,
    env: { ...process.env, KEYSWITCHER_TEST_RESULT: resultPath },
  };
  const processResult = process.platform === 'win32'
    ? spawnSync('cmd.exe', ['/d', '/s', '/c', `code ${args.map(arg => `"${arg}"`).join(' ')}`], { ...options, windowsVerbatimArguments: true })
    : spawnSync('code', args, options);
  if (processResult.error) throw processResult.error;
  if (!fs.existsSync(resultPath)) {
    const logsDirectory = path.join(userData, 'logs');
    if (fs.existsSync(logsDirectory)) {
      for (const session of fs.readdirSync(logsDirectory)) {
        const mainLog = path.join(logsDirectory, session, 'main.log');
        if (fs.existsSync(mainLog) && fs.readFileSync(mainLog, 'utf8').includes('Code is currently being updated')) {
          throw new Error('VS Code is currently updating. Run test:host again after the update completes.');
        }
      }
    }
    throw new Error(`VS Code tests did not produce a result (exit ${processResult.status}). Logs: ${temporary}\n${processResult.stdout}\n${processResult.stderr}`);
  }
  const result = JSON.parse(fs.readFileSync(resultPath, 'utf8'));
  if (!result.passed) throw new Error(result.error);
  console.log(`PASS: ${result.checks} VS Code extension-host checks`);
} catch (error) {
  console.error(error);
  process.exitCode = 1;
} finally {
  if (!process.exitCode) fs.rmSync(temporary, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
}
