import { statSync } from 'node:fs';
import { buildProjectReadmeContext, readmePathFor } from './project-readme.mjs';

export function createProjectReadmePlugin({ workspaceRoot }) {
  return async ({ directory }) => {
    let readmePath = null;
    let cachedMtimeMs = null;
    let cachedText = null;

    try {
      readmePath = readmePathFor({ cwd: directory, workspaceRoot });
    } catch {
      readmePath = null;
    }

    return {
      'experimental.chat.system.transform': async (_input, output) => {
        try {
          if (!readmePath) return;
          const { mtimeMs } = statSync(readmePath);
          if (mtimeMs !== cachedMtimeMs) {
            cachedMtimeMs = mtimeMs;
            cachedText = buildProjectReadmeContext({ cwd: directory, workspaceRoot });
          }
          if (cachedText && output && Array.isArray(output.system)) {
            output.system.push(cachedText);
          }
        } catch {
          // 任何例外都吞掉，不 push、不阻擋 session
        }
      },
    };
  };
}
