import { statSync } from 'node:fs';
import { buildProjectReadmeContext, readmePathFor } from './project-readme.mjs';

// 會送出模型請求的 v2 掛點；context 是主對話，另外兩個是壓縮與單次生成
const V2_HOOKS = ['context', 'compaction', 'generate'];

function createReader({ directory, workspaceRoot }) {
  const readmePath = readmePathFor({ cwd: directory, workspaceRoot });
  let cachedMtimeMs = null;
  let cachedText = null;

  return () => {
    try {
      if (!readmePath) return null;
      const { mtimeMs } = statSync(readmePath);
      if (mtimeMs !== cachedMtimeMs) {
        cachedMtimeMs = mtimeMs;
        cachedText = buildProjectReadmeContext({ cwd: directory, workspaceRoot });
      }
      return cachedText;
    } catch {
      // 任何例外都吞掉，不注入、不阻擋 session
      return null;
    }
  };
}

export function createProjectReadmePlugin({ workspaceRoot }) {
  return {
    id: 'redbean-flow.project-readme',

    // opencode v2：system 是 { type, text } 物件陣列
    async setup(ctx) {
      const read = createReader({ directory: ctx.location.directory, workspaceRoot });
      for (const name of V2_HOOKS) {
        await ctx.session.hook(name, (input) => {
          const text = read();
          if (text && Array.isArray(input?.system)) input.system.push({ type: 'text', text });
        });
      }
    },

    // opencode v1：system 是字串陣列
    async server({ directory }) {
      const read = createReader({ directory, workspaceRoot });
      return {
        'experimental.chat.system.transform': async (_input, output) => {
          const text = read();
          if (text && Array.isArray(output?.system)) output.system.push(text);
        },
      };
    },
  };
}
