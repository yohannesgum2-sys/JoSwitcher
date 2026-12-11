'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const jsonc = require('jsonc-parser');
const { normalizeKey, readRemaps, bindingFor, updateKeybindings } = require('../src/remaps');

const remaps = readRemaps([
  { id: 'copy', key: 'CTRL+ALT+C', target: { command: 'editor.action.clipboardCopyAction' } },
  { id: 'letter', key: 'f6', target: { text: 'λ' }, enabled: false },
]);

test('validates source shortcut syntax and rejects modifier-only remaps', () => {
  assert.equal(normalizeKey(' Ctrl+K   Ctrl+J '), 'ctrl+k ctrl+j');
  assert.equal(normalizeKey('shift+='), 'shift+=');
  assert.equal(normalizeKey('ctrl+[KeyA]'), 'ctrl+[keya]');
  assert.equal(normalizeKey('ctrl+alt+j'), normalizeKey('alt+ctrl+j'));
  assert.throws(() => normalizeKey('ctrl'), /Standalone modifier/);
  assert.throws(() => normalizeKey('ctrl+ctrl+a'), /shortcut syntax/);
  assert.throws(() => normalizeKey('ctrl+notakey'), /Unsupported key/);
});

test('rejects duplicate normalized sources and IDs', () => {
  assert.throws(() => readRemaps([...remaps, { id: 'duplicate', key: 'ctrl+alt+c', target: { text: 'x' } }]), /Duplicate/);
  assert.throws(() => readRemaps([...remaps, { id: 'duplicate', key: 'alt+ctrl+c', target: { text: 'x' } }]), /Duplicate/);
  assert.throws(() => readRemaps([...remaps, { id: 'copy', key: 'f7', target: { text: 'x' } }]), /Duplicate/);
});

test('rejects invalid, ambiguous, recursive targets and invalid contexts', () => {
  for (const target of [{}, { text: '' }, { command: '' }, { text: 'x', command: 'copy' }, { command: 'keySwitcher.executeRemap' }]) {
    assert.throws(() => readRemaps([{ id: 'test', key: 'f6', target }]));
  }
  assert.throws(() => readRemaps([{ id: 'bad && true', key: 'f6', target: { text: 'x' } }]));
  assert.throws(() => readRemaps([{ id: 'good', key: 'f6', enabled: 'false', target: { text: 'x' } }]));
});

test('bindings are limited to editable editor focus and extension/remap contexts', () => {
  const binding = bindingFor(remaps[0]);
  assert.equal(binding.when, 'editorTextFocus && !editorReadonly && keySwitcher.enabled && keySwitcher.remap.copy');
  assert.deepEqual(binding.args, { keySwitcherId: 'copy' });
});

test('updates extension-owned shortcuts while preserving other entries and comments', () => {
  const text = `// My shortcuts\n[\n  // Keep this custom command\n  { "key": "f2", "command": "rename" },\n  { "key": "f3", "command": "keySwitcher.executeRemap", "args": { "unrelated": true } },\n  { "key": "f9", "command": "keySwitcher.executeRemap", "args": { "keySwitcherId": "old" } },\n]\n`;
  const updated = updateKeybindings(text, remaps);
  const entries = jsonc.parse(updated);
  assert.equal(entries.length, 4);
  assert.equal(entries[0].command, 'rename');
  assert.deepEqual(entries[1].args, { unrelated: true });
  assert.equal(entries[2].args.keySwitcherId, 'copy');
  assert.equal(entries[3].args.keySwitcherId, 'letter');
  assert.match(updated, /My shortcuts/);
  assert.match(updated, /Keep this custom command/);
  assert.deepEqual(jsonc.parse(updateKeybindings(updated, remaps)), entries);
  assert.equal(jsonc.parse(updateKeybindings(updated, [])).length, 2);
});

test('supports empty files, comments, CRLF formatting, and command arguments', () => {
  const configured = readRemaps([{ id: 'snippet', key: 'f7', target: { command: 'editor.action.insertSnippet', args: { snippet: '${1:hello}' } } }]);
  const updated = updateKeybindings('// Empty config\r\n', configured, { insertSpaces: true, tabSize: 4, eol: '\r\n' });
  assert.match(updated, /Empty config/);
  assert.match(updated, /\r\n/);
  assert.equal(jsonc.parse(updated).length, 1);
  assert.deepEqual(configured[0].target, { command: 'editor.action.insertSnippet', args: { snippet: '${1:hello}' } });
});

test('refuses malformed user keybindings without returning a replacement', () => {
  assert.throws(() => updateKeybindings('[{"key":]', remaps), /syntax errors/);
  assert.throws(() => updateKeybindings('{}', remaps), /must contain an array/);
});
