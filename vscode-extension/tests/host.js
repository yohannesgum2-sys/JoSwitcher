'use strict';

const vscode = require('vscode');
const assert = require('node:assert/strict');
const jsonc = require('jsonc-parser');

async function runHostTests() {
  const extension = vscode.extensions.getExtension('joswitcher.joswitcher-vscode');
  assert.ok(extension, 'Development extension is discoverable');
  await extension.activate();
  const commands = await vscode.commands.getCommands();
  assert.ok(commands.includes('keySwitcher.addRemap'), 'Remap commands are registered');
  const config = vscode.workspace.getConfiguration('keySwitcher');
  const remaps = [
    { id: 'letter', key: 'f6', enabled: true, target: { text: 'λ' } },
    { id: 'down', key: 'ctrl+alt+j', enabled: true, target: { command: 'cursorDown' } },
  ];
  await config.update('remaps', remaps, vscode.ConfigurationTarget.Global);
  await config.update('enabled', true, vscode.ConfigurationTarget.Global);
  await vscode.commands.executeCommand('keySwitcher.applyRemaps');
  const shortcutsEditor = vscode.window.activeTextEditor;
  assert.ok(shortcutsEditor, 'Current profile shortcuts are open');
  assert.ok(shortcutsEditor.document.uri.path.endsWith('/keybindings.json'));
  const shortcutsDocument = shortcutsEditor.document;
  let entries = jsonc.parse(shortcutsDocument.getText());
  assert.equal(entries.filter(/** @param {any} item */ item => item.command === 'keySwitcher.executeRemap').length, 2);
  assert.match(entries.find(/** @param {any} item */ item => item.args?.keySwitcherId === 'letter').when, /editorTextFocus && !editorReadonly/);
  console.log('PASS: Extension activates and generates editor-scoped shortcuts');

  const document = await vscode.workspace.openTextDocument({ content: 'one\ntwo', language: 'plaintext' });
  const editor = await vscode.window.showTextDocument(document);
  editor.selections = [new vscode.Selection(0, 0, 0, 0), new vscode.Selection(1, 0, 1, 0)];
  await vscode.commands.executeCommand('keySwitcher.executeRemap', { keySwitcherId: 'letter' });
  assert.equal(document.getText(), 'λone\nλtwo', 'Text targets use VS Code multicursor typing');
  editor.selection = new vscode.Selection(0, 0, 0, 0);
  await vscode.commands.executeCommand('keySwitcher.executeRemap', { keySwitcherId: 'down' });
  assert.equal(editor.selection.active.line, 1, 'Command target moves the cursor');
  console.log('PASS: Text targets and command targets execute inside the editor');

  await vscode.commands.executeCommand('keySwitcher.togglePause');
  assert.equal(vscode.workspace.getConfiguration('keySwitcher').get('enabled'), false);
  const original = document.getText();
  await vscode.commands.executeCommand('keySwitcher.executeRemap', { keySwitcherId: 'letter' });
  assert.equal(document.getText(), original, 'Pause blocks targets');
  await vscode.commands.executeCommand('keySwitcher.togglePause');
  await vscode.commands.executeCommand('keySwitcher.toggleRemap', remaps[0]);
  await vscode.commands.executeCommand('keySwitcher.executeRemap', { keySwitcherId: 'letter' });
  assert.equal(document.getText(), original, 'Individual disable blocks targets');
  console.log('PASS: Global pause and individual disable update live state');

  await vscode.window.showTextDocument(shortcutsDocument);
  const edits = new vscode.WorkspaceEdit();
  const existing = shortcutsDocument.getText();
  const custom = jsonc.applyEdits(existing, jsonc.modify(existing, [-1], { key: 'f9', command: 'cursorHome' }, { formattingOptions: { insertSpaces: true, tabSize: 2 } }));
  edits.replace(shortcutsDocument.uri, new vscode.Range(shortcutsDocument.positionAt(0), shortcutsDocument.positionAt(existing.length)), custom);
  assert.ok(await vscode.workspace.applyEdit(edits));
  await shortcutsDocument.save();
  await vscode.commands.executeCommand('keySwitcher.removeRemap', remaps[0]);
  entries = jsonc.parse(shortcutsDocument.getText());
  assert.equal(entries.filter(/** @param {any} item */ item => item.command === 'keySwitcher.executeRemap').length, 1);
  assert.ok(entries.some(/** @param {any} item */ item => item.key === 'f9' && item.command === 'cursorHome'));
  assert.equal(vscode.workspace.getConfiguration('keySwitcher').get('remaps', []).length, 1);
  console.log('PASS: Remove remap preserves unrelated user shortcuts and saves configuration');
}

async function run() {
  try {
    await runHostTests();
    if (process.env.KEYSWITCHER_TEST_RESULT) {
      require('node:fs').writeFileSync(process.env.KEYSWITCHER_TEST_RESULT, JSON.stringify({ passed: true, checks: 4 }));
    }
  } catch (error) {
    if (process.env.KEYSWITCHER_TEST_RESULT) {
      require('node:fs').writeFileSync(process.env.KEYSWITCHER_TEST_RESULT, JSON.stringify({ passed: false, error: String(error) }));
    }
    throw error;
  }
}

module.exports = { run };
