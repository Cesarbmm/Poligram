import { join } from 'node:path';
import { createInterface } from 'node:readline/promises';
import { adb, cli, flutter, root, run, stream } from './setup/process.mjs';
import { development, networkFor, stackStatus, start, stop } from './setup/backend.mjs';
import { seed } from './seed/seed.mjs';

const [action, mode = 'emulator', device] = process.argv.slice(2);
const app = join(root, 'app');

async function main() {
  switch (action) {
    case 'setup': {
      run('git', ['--version']);
      run('docker', ['version', '--format', '{{.Server.Version}}']);
      const version = run(cli, ['--version'], { capture: true });
      if (version !== '3.6.0') throw new Error('Instala Supabase CLI 3.6.0.');
      const sdk = JSON.parse(run(flutter, ['--version', '--machine'], { capture: true }));
      if (sdk.frameworkVersion !== '3.50.2') throw new Error('Instala Flutter 3.50.2.');
      run(flutter, ['doctor', '-v']);
      run(flutter, ['pub', 'get', '--enforce-lockfile'], { cwd: app });
      return;
    }
    case 'start': start(development); return;
    case 'stop': stop(development); return;
    case 'migrate': run(cli, ['migration', 'up', '--network-id', networkFor(development)]); return;
    case 'seed': await seed(development); return;
    case 'test':
      if (mode === 'backend') {
        const { testBackend } = await import('./test/backend.mjs');
        await testBackend();
        return;
      }
      run(flutter, ['analyze'], { cwd: app });
      run(flutter, ['test'], { cwd: app });
      return;
    case 'run':
    case 'apk': {
      if (!['emulator', 'usb', 'host'].includes(mode) || (device && !/^[a-zA-Z0-9._:-]+$/.test(device))) {
        throw new Error('Modo o identificador de dispositivo inválido.');
      }
      const info = stackStatus(development);
      if (mode === 'usb' && action === 'run') {
        run(adb, [...(device ? ['-s', device] : ['-d']), 'reverse', 'tcp:54321', 'tcp:54321']);
      }
      const host = mode === 'emulator' ? '10.0.2.2' : '127.0.0.1';
      const defines = ['--dart-define=SUPABASE_URL=http://' + host + ':54321',
        '--dart-define=SUPABASE_PUBLISHABLE_KEY=' + info.PUBLISHABLE_KEY];
      const command = action === 'apk' ? ['build', 'apk'] : ['run', ...(device ? ['-d', device] : [])];
      await stream(flutter, [...command, '--debug', ...defines], { cwd: app });
      return;
    }
    case 'reset': {
      if (!process.stdin.isTTY) throw new Error('Reinicia únicamente desde una terminal interactiva.');
      const prompt = createInterface({ input: process.stdin, output: process.stdout });
      let answer;
      try { answer = await prompt.question('Para borrar los datos locales escribe poligram: '); }
      finally { prompt.close(); }
      if (answer !== 'poligram') throw new Error('Reinicio cancelado.');
      stop(development, { reset: true });
      start(development);
      return;
    }
    default: throw new Error('Comandos: setup, start, stop, run, apk, migrate, seed, test, reset.');
  }
}

try { await main(); }
catch (error) { console.error(error.message); process.exitCode = 1; }
