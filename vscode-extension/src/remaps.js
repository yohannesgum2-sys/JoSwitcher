'use strict';

const jsonc = require('jsonc-parser');

/** @typedef {{command: string, args?: unknown} | {text: string}} Target */
/** @typedef {{id: string, key: string, enabled: boolean, target: Target}} Remap */

const EXECUTE_COMMAND = 'keySwitcher.executeRemap';
const MODIFIERS = new Set(['ctrl', 'shift', 'alt', 'cmd', 'win', 'meta']);
const NAMED_KEYS = new Set([
  'backspace', 'tab', 'enter', 'escape', 'space', 'left', 'right', 'up', 'down',
  'home', 'end', 'pageup', 'pagedown', 'delete', 'insert', 'pausebreak',
  'capslock', 'numlock', 'scrolllock', 'contextmenu',
]);

/** @param {string} value */
function normalizeKey(value) {
  const key = value.trim().toLowerCase().replace(/\s+/g, ' ');
  if (!key) throw new Error('Enter a key or shortcut.');
  const normalized = [];
  for (const chord of key.split(' ')) {
    const parts = chord.split('+');
    const last = parts.pop() || '';
    if (parts.some(part => !MODIFIERS.has(part)) || new Set(parts).size !== parts.length) {
      throw new Error('Use VS Code shortcut syntax, such as ctrl+alt+j or shift+f6.');
    }
    if (MODIFIERS.has(last)) throw new Error('Standalone modifier keys cannot be remapped by VS Code.');
    if (!(/^[a-z0-9]$/.test(last) || /^[`\-=[\]\\;',./]$/.test(last)
      || /^f([1-9]|1[0-9]|2[0-4])$/.test(last) || NAMED_KEYS.has(last)
      || /^\[(key[a-z]|digit[0-9]|f([1-9]|1[0-9]|2[0-4])|[a-z][a-z0-9]+)\]$/.test(last))) {
      throw new Error(`Unsupported key "${last}". Use a letter, named key, function key, or [scanCode].`);
    }
    normalized.push([...parts.sort(), last].join('+'));
  }
  return normalized.join(' ');
}

/** @param {unknown} value @returns {Remap[]} */
function readRemaps(value) {
  if (!Array.isArray(value)) throw new Error('keySwitcher.remaps must be an array.');
  const ids = new Set();
  const keys = new Set();
  return value.map(item => {
    if (!item || typeof item !== 'object' || typeof item.id !== 'string'
      || !/^[a-zA-Z][a-zA-Z0-9_-]{0,63}$/.test(item.id)) {
      throw new Error('Every remap needs a unique ID beginning with a letter.');
    }
    if (typeof item.key !== 'string') throw new Error(`Missing source key for ${item.id}.`);
    const key = normalizeKey(item.key);
    if (ids.has(item.id) || keys.has(key)) throw new Error(`Duplicate remap ID or source key: ${key}.`);
    ids.add(item.id);
    keys.add(key);
    if (item.enabled !== undefined && typeof item.enabled !== 'boolean') {
      throw new Error(`enabled must be true or false for ${item.id}.`);
    }
    const target = item.target;
    if (!target || typeof target !== 'object') throw new Error(`Missing target for ${key}.`);
    const hasCommand = Object.hasOwn(target, 'command');
    const hasText = Object.hasOwn(target, 'text');
    if (hasCommand === hasText) throw new Error(`Choose either a command or text target for ${key}.`);
    if (hasCommand && (typeof target.command !== 'string' || !target.command.trim()
      || target.command === EXECUTE_COMMAND)) {
      throw new Error(`Invalid or recursive command target for ${key}.`);
    }
    if (hasText && (typeof target.text !== 'string' || !target.text)) {
      throw new Error(`Text target cannot be empty for ${key}.`);
    }
    return { id: item.id, key, enabled: item.enabled !== false, target };
  });
}

/** @param {Remap} remap */
function bindingFor(remap) {
  return {
    key: remap.key,
    command: EXECUTE_COMMAND,
    args: { keySwitcherId: remap.id },
    when: `editorTextFocus && !editorReadonly && keySwitcher.enabled && keySwitcher.remap.${remap.id}`,
  };
}

/** @param {unknown} value */
function isOwnedBinding(value) {
  if (!value || typeof value !== 'object') return false;
  const binding = /** @type {{command?: unknown, args?: {keySwitcherId?: unknown}}} */ (value);
  return binding.command === EXECUTE_COMMAND && typeof binding.args?.keySwitcherId === 'string';
}

/**
 * Apply only extension-owned entries, preserving other shortcuts and JSONC comments.
 * @param {string} text
 * @param {Remap[]} remaps
 * @param {import('jsonc-parser').FormattingOptions} [formatting]
 */
function updateKeybindings(text, remaps, formatting = { insertSpaces: true, tabSize: 2, eol: '\n' }) {
  /** @type {import('jsonc-parser').ParseError[]} */
  const errors = [];
  const tree = jsonc.parseTree(text, errors, { allowTrailingComma: true, allowEmptyContent: true });
  if (errors.length) throw new Error('Fix syntax errors in keybindings.json before applying remaps.');
  if (tree && tree.type !== 'array') throw new Error('keybindings.json must contain an array.');
  if (!tree) text += `${text && !text.endsWith('\n') ? formatting.eol || '\n' : ''}[]`;
  const entries = /** @type {unknown[]} */ (jsonc.parse(text));
  const options = { formattingOptions: formatting };
  for (let index = entries.length - 1; index >= 0; index -= 1) {
    if (isOwnedBinding(entries[index])) {
      text = jsonc.applyEdits(text, jsonc.modify(text, [index], undefined, options));
    }
  }
  for (const remap of remaps) {
    text = jsonc.applyEdits(text, jsonc.modify(text, [-1], bindingFor(remap), options));
  }
  return text;
}

/** @param {Remap} remap */
function targetLabel(remap) {
  return 'text' in remap.target ? `Type ${JSON.stringify(remap.target.text)}` : remap.target.command;
}

module.exports = { EXECUTE_COMMAND, normalizeKey, readRemaps, bindingFor, isOwnedBinding, updateKeybindings, targetLabel };
