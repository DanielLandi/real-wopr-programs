// Which programs have no binary — asked of tools/missing.py, which owns the
// language -> toolchain table and the words, so the CLI and `make build` say
// the same thing.

import { execFile } from "node:child_process";
import { promisify } from "node:util";

const run = promisify(execFile);

export interface Missing {
  id: string;
  title: string;
  language: string;
  numbers: string[];
  tool: string;
  install: string;
  dir: string;
}

export interface MissingReport {
  items: Missing[];
  /** Human-readable; empty when everything built. */
  text: string;
}

export async function missingPrograms(packRoot: string): Promise<MissingReport> {
  try {
    const [json, text] = await Promise.all([
      run("python3", ["tools/missing.py", "--json"], { cwd: packRoot }),
      run("python3", ["tools/missing.py"], { cwd: packRoot }),
    ]);
    return { items: JSON.parse(json.stdout) as Missing[], text: text.stdout };
  } catch {
    return { items: [], text: "" }; // advice only; never why a stack does not start
  }
}
