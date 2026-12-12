import { delimiter, join } from 'node:path';
import { cli, root, run, windows } from './process.mjs';

export const development = { id: 'poligram', cwd: root, port: 54321, emailPort: 54324 };
export const networkFor = (stack) => stack.id + '-local';
const safeHosts = new Set(['127.0.0.1', '::1']);

export function stackStatus(stack) {
  const info = JSON.parse(run(cli, ['status', '-o', 'json'], { cwd: stack.cwd, capture: true }));
  const url = new URL(info.API_URL);
  if (url.protocol !== 'http:' || !['127.0.0.1', 'localhost'].includes(url.hostname)
      || Number(url.port) !== stack.port) throw new Error('API local inesperada.');
  assertLocalPorts(stack);
  return { ...info, API_URL: url.origin };
}

export function assertLocalPorts(stack) {
  const names = run('docker', ['ps', '--format', '{{.Names}}'], { capture: true })
    .split(/\r?\n/).filter((name) => name.startsWith('supabase_') && name.endsWith('_' + stack.id));
  if (!names.includes('supabase_kong_' + stack.id)) throw new Error('Falta el gateway Docker de Poligram.');
  const mappings = JSON.parse(run('docker', ['inspect', ...names], { capture: true }));
  for (const item of mappings) {
    for (const bindings of Object.values(item.NetworkSettings.Ports ?? {})) {
      if ((bindings ?? []).some((binding) => !safeHosts.has(binding.HostIp))) {
        throw new Error(item.Name + ' publicó un puerto fuera de loopback.');
      }
    }
  }
}

export function start(stack) {
  const network = networkFor(stack);
  const existing = run('docker', ['network', 'ls', '--format', '{{.Name}}'], { capture: true }).split(/\r?\n/);
  if (!existing.includes(network)) run('docker', ['network', 'create', '-o',
    'com.docker.network.bridge.host_binding_ipv4=127.0.0.1', network], { capture: true });
  const env = { ...process.env };
  if (windows) {
    env.POLIGRAM_REAL_DOCKER = run('where.exe', ['docker.exe'], { capture: true }).split(/\r?\n/)[0];
    const shim = run('powershell.exe', ['-NoProfile', '-File',
      join(root, 'scripts/setup/windows-loopback.ps1')], { capture: true });
    const pathKey = Object.keys(env).find((key) => key.toLowerCase() === 'path') ?? 'PATH';
    env[pathKey] = shim + delimiter + (env[pathKey] ?? '');
  }
  try {
    run(cli, ['start', '--network-id', network], { cwd: stack.cwd, env, capture: true });
    assertLocalPorts(stack);
  } catch (error) {
    stop(stack);
    throw error;
  }
  console.log('Supabase disponible en http://127.0.0.1:' + stack.port);
}

export function stop(stack, { reset = false } = {}) {
  run(cli, ['stop', '--project-id', stack.id, ...(reset ? ['--no-backup'] : [])], { cwd: stack.cwd });
}
