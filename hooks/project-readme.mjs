import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

function projectNameFor(cwd) {
  try {
    const output = execFileSync('git', ['worktree', 'list', '--porcelain'], {
      cwd,
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
      windowsHide: true,
    });
    const firstLine = output.split(/\r?\n/).find((line) => line.startsWith('worktree '));
    if (!firstLine) return null;
    const mainWorktreePath = firstLine.slice('worktree '.length).trim();
    if (!mainWorktreePath) return null;
    return path.basename(mainWorktreePath);
  } catch {
    return null;
  }
}

export function readmePathFor({ cwd, workspaceRoot }) {
  try {
    const projectName = projectNameFor(cwd);
    if (!projectName) return null;
    const readmePath = path.join(workspaceRoot, `${projectName}_Doc`, 'README.md');
    if (!existsSync(readmePath)) return null;
    return readmePath;
  } catch {
    return null;
  }
}

function countLines(text) {
  if (text === '') return 0;
  const lines = text.split(/\r?\n/);
  if (lines.length > 0 && lines[lines.length - 1] === '') lines.pop();
  return lines.length;
}

export function buildProjectReadmeContext({ cwd, workspaceRoot }) {
  try {
    const readmePath = readmePathFor({ cwd, workspaceRoot });
    if (!readmePath) return null;
    const content = readFileSync(readmePath, 'utf8');
    const absolutePath = path.resolve(readmePath);
    const header = `以下是 ${absolutePath} 的內容（個人工作區規則，由 redbean-flow 自動載入，不需再讀一次）`;
    let result = `${header}\n\n${content}`;
    if (countLines(content) > 200) {
      result += '\n⚠️ 此 README 超過 200 行，每次 session 都會載入，建議瘦身。';
    }
    return result;
  } catch {
    return null;
  }
}

function readWorkspaceRootArg(argv) {
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === '--workspace-root') {
      const value = argv[i + 1];
      if (typeof value === 'string' && value.length > 0) return value;
    }
  }
  return null;
}

function readCwdFromStdin() {
  try {
    if (process.stdin.isTTY) return null;
    const raw = readFileSync(0, 'utf8').replace(/^\uFEFF/, ''); // PowerShell 5.1 管線可能在開頭送出 BOM
    if (!raw || !raw.trim()) return null;
    const parsed = JSON.parse(raw);
    if (parsed && typeof parsed.cwd === 'string' && parsed.cwd.length > 0) {
      return parsed.cwd;
    }
    return null;
  } catch {
    return null;
  }
}

function runCli() {
  try {
    const workspaceRoot = readWorkspaceRootArg(process.argv.slice(2));
    if (!workspaceRoot) return;
    const cwd = readCwdFromStdin() || process.cwd();
    const context = buildProjectReadmeContext({ cwd, workspaceRoot });
    if (context) process.stdout.write(context);
  } catch {
    // 任何例外都吞掉，確保 hook 永遠不阻擋 session
  }
}

function isDirectRun() {
  try {
    if (!process.argv[1]) return false;
    return import.meta.url === pathToFileURL(process.argv[1]).href;
  } catch {
    return false;
  }
}

if (isDirectRun()) {
  runCli();
  process.exitCode = 0;
}
