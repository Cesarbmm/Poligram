import { createHash, randomBytes } from 'node:crypto';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { stackStatus } from '../setup/backend.mjs';
import { root, run } from '../setup/process.mjs';

export const image = readFileSync(join(root, 'app/assets/brand/monogram.png'));
export const fixtureEmail = (n) => 'poligram-fixture-' + String(n).padStart(3, '0') + '@epn.edu.ec';
export const fixtureId = (name, n) => createHash('md5').update('poligram:' + name + ':' + n).digest('hex')
  .replace(/^(........)(....)(....)(....)(............)$/, '$1-$2-$3-$4-$5');

export function fixtureCredentials(stack) {
  return JSON.parse(readFileSync(join(stack.cwd, '.local/fixture-credentials.json'), 'utf8'));
}

export async function request(status, path, options = {}) {
  const { key = status.ANON_KEY, token = key, body, headers, method = 'GET' } = options;
  return fetch(status.API_URL + path, {
    method,
    headers: { apikey: key, Authorization: 'Bearer ' + token, Connection: 'close',
      ...(body != null ? { 'Content-Type': 'application/json' } : {}), ...headers },
    body: body == null || Buffer.isBuffer(body) ? body : JSON.stringify(body),
    signal: AbortSignal.timeout(15000),
  });
}

export async function checked(response, operation) {
  if (!response.ok) throw new Error(operation + ' devolvió HTTP ' + response.status + ' ' + (await response.text()).slice(0, 300));
  return response.status === 204 ? null : response.json();
}

export async function seed(stack) {
  const status = stackStatus(stack);
  const passwordPath = join(stack.cwd, '.local/fixture-credentials.json');
  mkdirSync(join(stack.cwd, '.local'), { recursive: true });
  try {
    writeFileSync(passwordPath, JSON.stringify({ password: randomBytes(22).toString('base64url') }) + '\n',
      { flag: 'wx', mode: 0o600 });
  } catch (error) {
    if (error.code !== 'EEXIST') throw error;
  }
  const { password } = fixtureCredentials(stack);
  const admin = { key: status.SERVICE_ROLE_KEY };
  const users = new Map();
  for (let page = 1; ; page++) {
    const reply = await checked(await request(status, '/auth/v1/admin/users?per_page=200&page=' + page, admin),
      'listar cuentas locales');
    for (const user of reply.users) users.set(user.email, user);
    if (reply.users.length < 200) break;
  }

  const ids = [];
  for (let n = 1; n <= 120; n++) {
    const email = fixtureEmail(n);
    let user = users.get(email);
    if (user && user.app_metadata?.poligram_fixture !== n) {
      throw new Error('Una dirección de datos de prueba ya pertenece a otra cuenta.');
    }
    if (!user) {
      user = await checked(await request(status, '/auth/v1/admin/users', {
        ...admin, method: 'POST', body: { email, password, email_confirm: true, app_metadata: { poligram_fixture: n } },
      }), 'crear cuenta local ' + n);
    }
    ids.push(user.id);
  }

  const assets = [
    ['post-media', 'post', [31, 32, 33]], ['event-media', 'event', [9, 10]],
    ['marketplace-media', 'listing', [1, 2, 3]], ['chat-media', 'message', [1]],
    ['avatars', null, [2]], ['covers', null, [4]],
  ];
  for (const [bucket, entity, numbers] of assets) {
    for (const number of numbers) {
      const folder = entity ? fixtureId(entity, number) : ids[number - 1];
      await checked(await request(status, '/storage/v1/object/' + bucket + '/' + folder + '/muestra.png', {
        ...admin, method: 'POST', body: image,
        headers: { 'Content-Type': 'image/png', 'x-upsert': 'true' },
      }), 'subir imagen para ' + bucket);
    }
  }

  const sql = readFileSync(join(root, 'supabase/seed.sql'), 'utf8');
  run('docker', ['exec', '-i', 'supabase_db_' + stack.id, 'psql', '-U', 'postgres', '-d', 'postgres',
    '-v', 'ON_ERROR_STOP=1', '-v', 'fixture_users=' + JSON.stringify(ids),
    '-v', 'fixture_image_bytes=' + image.length], { input: sql, capture: true });
  console.log('Seed local aplicado para 120 cuentas de prueba.');
}
