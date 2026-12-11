'use strict';

const vscode = require('vscode');
const { randomUUID } = require('node:crypto');
const { EXECUTE_COMMAND, normalizeKey, readRemaps, updateKeybindings, targetLabel } = require('./remaps');

/** @typedef {import('./remaps').Remap} Remap */

class RemapTree {
  constructor() {
    /** @type {Remap[]} */
    this.remaps = [];
    this.changed = new vscode.EventEmitter();
    this.onDidChangeTreeData = this.changed.event;
  }
  getChildren() { return this.remaps; }
  /** @param {Remap} remap */
  getTreeItem(remap) {
    const item = new vscode.TreeItem(remap.key);
    item.id = remap.id;
    item.description = targetLabel(remap);
    item.tooltip = `${remap.enabled ? 'Enabled' : 'Disabled'}: ${remap.key} → ${targetLabel(remap)}\nActive only in editable VS Code editors.`;
    item.contextValue = 'keySwitcher.remap';
    item.iconPath = new vscode.ThemeIcon(remap.enabled ? 'check' : 'circle-slash');
    return item;
  }
  /** @param {Remap[]} remaps */
  refresh(remaps) { this.remaps = remaps; this.changed.fire(undefined); }
  dispose() { this.changed.dispose(); }
}

/** @param {vscode.ExtensionContext} context */
function activate(context) {
  const tree = new RemapTree();
  const status = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Right, 20);
  status.command = 'keySwitcher.togglePause';
  const knownIds = new Set();
  const configuration = () => vscode.workspace.getConfiguration('keySwitcher');
  const getRemaps = () => readRemaps(configuration().get('remaps', []));
  let refreshQueue = Promise.resolve();

  async function refreshState() {
    let remaps = getRemaps();
    const enabled = configuration().get('enabled', true);
    await vscode.commands.executeCommand('setContext', 'keySwitcher.enabled', enabled);
    await vscode.commands.executeCommand('setContext', 'keySwitcher.empty', remaps.length === 0);
    const current = new Map(remaps.map(remap => [remap.id, remap.enabled]));
    for (const id of current.keys()) knownIds.add(id);
    for (const id of knownIds) {
      await vscode.commands.executeCommand('setContext', `keySwitcher.remap.${id}`, current.get(id) === true);
    }
    tree.refresh(remaps);
    status.text = enabled ? '$(keyboard) JoSwitcher' : '$(debug-pause) JoSwitcher';
    status.tooltip = enabled ? 'Editor remaps enabled. Click to pause.' : 'Editor remaps paused. Click to resume.';
    status.show();
  }

  function refresh() {
    refreshQueue = refreshQueue.catch(() => {}).then(refreshState).catch(async error => {
      await vscode.commands.executeCommand('setContext', 'keySwitcher.enabled', false);
      tree.refresh([]);
      status.text = '$(warning) JoSwitcher';
      status.tooltip = 'Invalid JoSwitcher settings. Open settings to fix them.';
      status.show();
      void vscode.window.showErrorMessage(error.message);
    });
    return refreshQueue;
  }

  /** @param {Remap[]} remaps */
  async function saveRemaps(remaps) {
    await configuration().update('remaps', remaps, vscode.ConfigurationTarget.Global);
    await refresh();
  }

  async function applyRemaps() {
    const remaps = getRemaps();
    await vscode.commands.executeCommand('workbench.action.openGlobalKeybindingsFile');
    let editor = vscode.window.activeTextEditor;
    for (let attempt = 0; attempt < 40 && (!editor || !editor.document.uri.path.endsWith('/keybindings.json')); attempt += 1) {
      await new Promise(resolve => setTimeout(resolve, 50));
      editor = vscode.window.activeTextEditor;
    }
    if (!editor || !editor.document.uri.path.endsWith('/keybindings.json')) {
      throw new Error('Could not open the current VS Code profile’s keybindings.json. Open Keyboard Shortcuts (JSON) and try again.');
    }
    const document = editor.document;
    const original = document.getText();
    const updated = updateKeybindings(original, remaps, {
      insertSpaces: editor.options.insertSpaces !== false,
      tabSize: typeof editor.options.tabSize === 'number' ? editor.options.tabSize : 2,
      eol: document.eol === vscode.EndOfLine.CRLF ? '\r\n' : '\n',
    });
    if (updated !== original) {
      const edit = new vscode.WorkspaceEdit();
      edit.replace(document.uri, new vscode.Range(document.positionAt(0), document.positionAt(original.length)), updated);
      if (!await vscode.workspace.applyEdit(edit) || !await document.save()) {
        throw new Error('Could not save keyboard shortcuts. Check whether keybindings.json is writable.');
      }
    }
    await refresh();
    void vscode.window.showInformationMessage(`Applied ${remaps.length} JoSwitcher remap${remaps.length === 1 ? '' : 's'}.`);
  }

  async function addRemap() {
    const remaps = getRemaps();
    const source = await vscode.window.showInputBox({
      title: 'JoSwitcher: Source key',
      prompt: 'VS Code shortcut syntax: f6, ctrl+alt+j, or ctrl+k ctrl+j. Acts only in editable editors.',
      placeHolder: 'ctrl+alt+j',
      validateInput(value) {
        try {
          const key = normalizeKey(value);
          return remaps.some(remap => remap.key === key) ? 'That source already has a remap.' : undefined;
        } catch (error) { return /** @type {Error} */ (error).message; }
      },
    });
    if (source === undefined) return;
    const choice = await vscode.window.showQuickPick([
      { label: 'Common key action', description: 'Enter, Tab, Backspace, arrows, copy/paste, and more', actionType: 'key' },
      { label: 'VS Code command', description: 'Choose any available editor or extension command', actionType: 'command' },
      { label: 'Insert text', description: 'Type a character or text at the cursor', actionType: 'text' },
    ], { title: 'JoSwitcher: Target action' });
    if (!choice) return;
    /** @type {import('./remaps').Target | undefined} */
    let target;
    if (choice.actionType === 'text') {
      const text = await vscode.window.showInputBox({ title: 'JoSwitcher: Text to type', prompt: 'Inserted through VS Code’s typing command; supports multiple cursors.', validateInput: value => value ? undefined : 'Enter at least one character.' });
      if (text === undefined) return;
      target = { text };
    } else if (choice.actionType === 'command') {
      const commands = (await vscode.commands.getCommands(true)).filter(command => command !== EXECUTE_COMMAND).sort();
      const command = await vscode.window.showQuickPick(commands, { title: 'JoSwitcher: Choose a command', matchOnDescription: true });
      if (!command) return;
      target = { command };
    } else {
      const action = await vscode.window.showQuickPick([
        { label: 'Enter', target: { text: '\n' } },
        { label: 'Tab', target: { command: 'tab' } },
        { label: 'Backspace', target: { command: 'deleteLeft' } },
        { label: 'Delete', target: { command: 'deleteRight' } },
        { label: 'Left', target: { command: 'cursorLeft' } },
        { label: 'Right', target: { command: 'cursorRight' } },
        { label: 'Up', target: { command: 'cursorUp' } },
        { label: 'Down', target: { command: 'cursorDown' } },
        { label: 'Home', target: { command: 'cursorHome' } },
        { label: 'End', target: { command: 'cursorEnd' } },
        { label: 'Copy', target: { command: 'editor.action.clipboardCopyAction' } },
        { label: 'Cut', target: { command: 'editor.action.clipboardCutAction' } },
        { label: 'Paste', target: { command: 'editor.action.clipboardPasteAction' } },
        { label: 'Undo', target: { command: 'undo' } },
        { label: 'Redo', target: { command: 'redo' } },
      ], { title: 'JoSwitcher: Common key action' });
      if (!action) return;
      target = action.target;
    }
    remaps.push({ id: `r${randomUUID().replace(/-/g, '')}`, key: normalizeKey(source), enabled: true, target });
    await saveRemaps(remaps);
    await applyRemaps();
  }

  /** @param {Remap | undefined} item */
  async function pickRemap(item) {
    const remaps = getRemaps();
    if (item) return remaps.find(remap => remap.id === item.id);
    if (!remaps.length) { void vscode.window.showInformationMessage('No remaps configured. Use JoSwitcher: Add Remap.'); return undefined; }
    const choice = await vscode.window.showQuickPick(remaps.map(remap => ({ label: remap.key, description: targetLabel(remap), remap })), { title: 'JoSwitcher: Choose a remap' });
    return choice?.remap;
  }

  /** @param {unknown} args */
  async function executeRemap(args) {
    await refreshQueue;
    const id = args && typeof args === 'object' && 'keySwitcherId' in args ? args.keySwitcherId : undefined;
    if (!configuration().get('enabled', true) || typeof id !== 'string') return;
    const remap = getRemaps().find(item => item.id === id && item.enabled);
    if (!remap || !vscode.window.activeTextEditor) return;
    if ('text' in remap.target) {
      await vscode.commands.executeCommand('type', { text: remap.target.text });
    } else {
      await vscode.commands.executeCommand(remap.target.command, remap.target.args);
    }
  }

  /** @param {string} name @param {(...args: any[]) => unknown} handler */
  function register(name, handler) {
    context.subscriptions.push(vscode.commands.registerCommand(name, async (...args) => {
      try { return await handler(...args); }
      catch (error) { void vscode.window.showErrorMessage(`JoSwitcher: ${/** @type {Error} */ (error).message}`); }
    }));
  }

  register('keySwitcher.addRemap', addRemap);
  register('keySwitcher.applyRemaps', applyRemaps);
  register('keySwitcher.removeRemap', async item => {
    const remap = await pickRemap(item);
    if (!remap) return;
    await saveRemaps(getRemaps().filter(current => current.id !== remap.id));
    await applyRemaps();
  });
  register('keySwitcher.toggleRemap', async item => {
    const remap = await pickRemap(item);
    if (remap) await saveRemaps(getRemaps().map(current => current.id === remap.id ? { ...current, enabled: !current.enabled } : current));
  });
  register('keySwitcher.togglePause', async () => {
    await configuration().update('enabled', !configuration().get('enabled', true), vscode.ConfigurationTarget.Global);
    await refresh();
  });
  register('keySwitcher.openSettings', () => vscode.commands.executeCommand('workbench.action.openSettings', '@ext:joswitcher.joswitcher-vscode'));
  register(EXECUTE_COMMAND, executeRemap);
  context.subscriptions.push(tree, status, vscode.window.registerTreeDataProvider('keySwitcher.remapsView', tree),
    vscode.workspace.onDidChangeConfiguration(event => { if (event.affectsConfiguration('keySwitcher')) void refresh(); }),
    { dispose() {
      void vscode.commands.executeCommand('setContext', 'keySwitcher.enabled', false);
      for (const id of knownIds) void vscode.commands.executeCommand('setContext', `keySwitcher.remap.${id}`, false);
    } });
  void refresh();
}

module.exports = { activate };
