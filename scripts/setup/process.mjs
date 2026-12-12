import { spawn, spawnSync } from 'node:child_process';
import { existsSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

export const root = fileURLToPath(new URL('../../', import.meta.url));
export const windows = process.platform === 'win32';
const flutterRoot = process.env.POLIGRAM_FLUTTER_ROOT;
const alternate = 'C:/PoligramSdk/flutter';
export const flutter = flutterRoot
  ? join(flutterRoot, 'bin', windows ? 'flutter.bat' : 'flutter')
  : windows && existsSync(join(alternate, 'bin/flutter.bat'))
    ? join(alternate, 'bin/flutter.bat')
    : windows ? 'flutter.bat' : 'flutter';
export const cli = process.env.POLIGRAM_SUPABASE_CLI
  || (windows && existsSync(join(process.env.LOCALAPPDATA ?? '', 'PoligramTools/supabase-3.6.0/supabase.exe'))
    ? join(process.env.LOCALAPPDATA, 'PoligramTools/supabase-3.6.0/supabase.exe') : 'supabase');
export const adb = (process.env.ANDROID_HOME || process.env.ANDROID_SDK_ROOT || windows)
  ? join(process.env.ANDROID_HOME || process.env.ANDROID_SDK_ROOT || join(process.env.LOCALAPPDATA, 'Android/Sdk'),
    'platform-tools', windows ? 'adb.exe' : 'adb')
  : 'adb';

function invocation(tool, args) {
  if (!windows || !tool.endsWith('.bat')) return { command: tool, parameters: args };
  if ([tool, ...args].some((value) => /["%\r\n]/.test(value))) {
    throw new Error('Argumento de comando inválido.');
  }
  return {
    command: process.env.ComSpec || 'cmd.exe',
    parameters: ['/d', '/s', '/c', '"' + [tool, ...args].map((value) => '"' + value + '"').join(' ') + '"'],
    windowsVerbatimArguments: true,
  };
}

export function run(tool, args, { cwd = root, env = process.env, capture = false, input } = {}) {
  const { command, parameters, windowsVerbatimArguments } = invocation(tool, args);
  const result = spawnSync(command, parameters, {
    cwd, env, windowsVerbatimArguments, encoding: 'utf8', input,
    stdio: [input == null ? 'inherit' : 'pipe', capture ? 'pipe' : 'inherit', capture ? 'pipe' : 'inherit'],
  });
  if (result.error) throw result.error;
  if (result.status !== 0) {
    if (capture && result.stderr) process.stderr.write(result.stderr);
    throw new Error(tool + ' terminó con código ' + result.status);
  }
  return result.stdout?.trim() ?? '';
}

export async function stream(tool, args, { cwd = root, env = process.env } = {}) {
  const { command, parameters, windowsVerbatimArguments } = invocation(tool, args);
  await new Promise((resolve, reject) => {
    const child = spawn(command, parameters, { cwd, env, windowsVerbatimArguments, stdio: 'inherit' });
    child.once('error', reject);
    child.once('exit', (status) => status === 0 ? resolve() : reject(new Error(tool + ' terminó con código ' + status)));
  });
}
