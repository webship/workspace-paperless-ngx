import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-paperless-ngx.sh');
const STAND_INS = path.join(PKG, 'tests', 'fixtures', 'stand-ins.sh');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const tmp = (name: string) => fs.mkdtempSync(path.join(os.tmpdir(), `paperless-ngx-${name}-`));
const IMAGE = 'ghcr.io/paperless-ngx/paperless-ngx@sha256:8508853b8a0f8394074260957d0be186c8c64f346973b24a7583de4580f306b9';
const REDIS = 'docker.io/library/redis@sha256:c64b96d6536e15e0ab770ad32fd52e8022ba87cd2c3bcc97c031e50a75176ad3';

// The cucumber.js webship-js 2.0.19 scaffolds (bin/init-webship.js), as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    timeout: 30000,
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
      selectors: {
        css: {},
      },
    },
  },
};
`;

/** Run bash with the stand-ins and the plugin's functions sourced; every call of a stand-in is written to LOG. */
function bash(script: string, env: Record<string, string> = {}) {
  const dir = tmp('run');
  const log = path.join(dir, 'calls.log');
  const r = spawnSync('bash', ['-c', `source ${STAND_INS}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', cwd: env.CWD || dir, env: { ...process.env, LOG: log, ...env } });
  const calls = fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '';
  return { status: r.status, stdout: r.stdout, stderr: r.stderr, calls, dir };
}

/** A workspace with the tooling folder the installer would have filled, and a project folder. */
function workspace(kind: 'paperless' | 'drupal') {
  const root = tmp('ws');
  const dir = path.join(root, 'dev', 'pn1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: pn1\ntype: ${kind === 'drupal' ? 'drupal11' : 'php'}\n`);
  if (kind !== 'drupal') fs.writeFileSync(path.join(dir, '.ddev', 'config.paperless-ngx.yaml'), '# Paperless-ngx in this project.\n');
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'pn1', devDependencies: { 'webship-js': '^2.0.20' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plug = path.join(scripts, 'plugins', 'paperless-ngx');
  fs.mkdirSync(plug, { recursive: true });
  for (const f of ['testing/site.feature', 'scripts/paperless-ngx-admin.py', 'scripts/webship_paperless_settings.py']) {
    fs.copyFileSync(path.join(PKG, f), path.join(plug, path.basename(f)));
  }
  return { root, dir, scripts };
}

function loadConfig(file: string, env: Record<string, string> = {}) {
  const r = spawnSync(process.execPath, ['-e', 'process.stdout.write(JSON.stringify(require(process.argv[1])))', file], { encoding: 'utf8', env: { ...process.env, ...env } });
  assert.strictEqual(r.status, 0, r.stderr);
  return JSON.parse(r.stdout);
}

// The app answers at once: no container is asked.
const HEALTHY = `paperless_ngx_healthy() { echo "healthy $1" >> "$LOG" ; return 0 ; } ;`;

test('no default users; the user tools make and remove the viewer through the app\'s own shell, its password on the input only', () => {
  const { root, dir } = workspace('paperless');
  const own = path.join(dir, '.webship-paperless');
  fs.mkdirSync(own);
  const r = bash('set_paperless_ngx_users ; echo "users=${#users[@]}" ; add_paperless_ngx_users ; ls -l .webship-paperless/webship-viewer-password | cut -c1-10 ; cat "$LOG.input" > input.txt ; cp .webship-paperless/webship-viewer-password pw.txt ; cancel_paperless_ngx_users', { WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'pn1', CWD: dir });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.stdout, /^users=0$/m);
  assert.match(r.stdout, /^-rw-------$/m, 'the password file is 0600');
  assert.match(r.calls, /^docker exec -i -u paperless -w \/usr\/src\/paperless\/src ddev-pn1-paperless python3 manage\.py shell -c exec\(open\('\/usr\/local\/share\/webship\/paperless-ngx-admin\.py'\)\.read\(\)\)$/m, 'the app\'s own shell in its container, the script mounted read-only');
  const input = fs.readFileSync(path.join(dir, 'input.txt'), 'utf8');
  const password = fs.readFileSync(path.join(dir, 'pw.txt'), 'utf8').trim();
  assert.ok(input.includes(password), 'the password goes on the input');
  assert.ok(!r.calls.includes(password), 'and never on a command line');
  assert.match(input, /^webship-viewer\nviewer\n/);
  assert.match(r.stdout, /The user webship-viewer is removed\./);
  assert.ok(!fs.existsSync(path.join(own, 'webship-viewer-password')), 'its file removed with it');
});

test('the user tools reach the same functions whether the platform is typed paperless-ngx or paperless_ngx', () => {
  const { root, dir } = workspace('paperless');
  fs.mkdirSync(path.join(dir, '.webship-paperless'));
  const r = bash('add_paperless-ngx_users && cancel_paperless-ngx_users && set_paperless-ngx_users && echo "users=${#users[@]}"', { WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'pn1', CWD: dir });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.stdout, /The user webship-viewer is made/);
  assert.match(r.stdout, /The user webship-viewer is removed\./);
  assert.match(r.stdout, /^users=0$/m);
});

test('the testing hook adds the step pack, the admin and the file of its password (read at the run), the address and a first feature, once', () => {
  const { dir, scripts } = workspace('paperless');
  const r = bash(`testing_configure_paperless_ngx ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'pn1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.strictEqual(JSON.parse(fs.readFileSync(path.join(dir, 'package.json'), 'utf8')).devDependencies['@webship-js/paperless-ngx-steps'], '^2.0.0');
  const config = loadConfig(path.join(dir, 'cucumber.js'), { PAPERLESS_PASSWORD_FILE: '' }).default;
  assert.ok(config.require.includes('node_modules/@webship-js/paperless-ngx-steps/tests/step-definitions/*.js'));
  assert.strictEqual(config.worldParameters.documentArchive.username, 'admin');
  assert.strictEqual(config.worldParameters.documentArchive.passwordFile, path.join(dir, '.webship-paperless', 'admin-password'), 'the project\'s own file, never the password');
  assert.strictEqual(config.worldParameters.launchUrl, 'https://pn1.ddev.site');
  assert.ok(fs.existsSync(path.join(dir, 'tests', 'features', 'site.feature')));
  const again = bash(`testing_configure_paperless_ngx ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'pn1' });
  assert.doesNotMatch(again.stdout, /cucumber\.js:|package\.json:|site\.feature/, 'a second run adds nothing');
});

test('the testing hook leaves any other project alone', () => {
  const { dir, scripts } = workspace('drupal');
  const r = bash(`testing_configure_paperless_ngx ${dir}`, { WORKSPACE_SCRIPTS: scripts });
  assert.strictEqual(r.status, 0);
  assert.strictEqual(r.stdout, '');
});

test('a new project on DDEV with SQLite: no database container, the app and Redis as services of the project, nginx sending the address, its settings, folders and admin', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash(`${HEALTHY} paperless_ngx_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'pn2', INSTALL: 'yes' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  const dir = path.join(root, 'dev', 'pn2');
  const own = path.join(dir, '.webship-paperless');
  assert.strictEqual(fs.statSync(own).mode & 0o777, 0o700);
  for (const f of ['admin-password', 'paperless.env', 'app-secret']) assert.strictEqual(fs.statSync(path.join(own, f)).mode & 0o777, 0o600, f);
  for (const d of ['data', 'media', 'consume', 'export']) assert.ok(fs.statSync(path.join(own, d)).isDirectory(), `the app's ${d} folder is in the project`);
  assert.strictEqual(fs.readFileSync(path.join(own, 'database'), 'utf8').trim(), 'sqlite');
  const password = fs.readFileSync(path.join(own, 'admin-password'), 'utf8');
  const secret = fs.readFileSync(path.join(own, 'app-secret'), 'utf8');
  assert.ok(password.length >= 20 && secret.length >= 50);
  assert.ok(!r.calls.includes(password) && !r.stdout.includes(password) && !r.calls.includes(secret), 'no secret on a command line or in the output');
  const env = fs.readFileSync(path.join(own, 'paperless.env'), 'utf8').split('\n');
  for (const line of ['PAPERLESS_REDIS=redis://redis:6379', 'PAPERLESS_URL=https://pn2.ddev.site', 'PAPERLESS_ALLOWED_HOSTS=pn2.ddev.site,127.0.0.1,localhost', 'PAPERLESS_DATA_DIR=/usr/src/paperless/data', 'PAPERLESS_MEDIA_ROOT=/usr/src/paperless/media', 'PAPERLESS_WEBSERVER_WORKERS=1', 'PAPERLESS_TASK_WORKERS=1', 'PAPERLESS_THREADS_PER_WORKER=1', 'PAPERLESS_PORT=8000', `USERMAP_UID=${process.getuid!()}`]) {
    assert.ok(env.includes(line), line);
  }
  assert.ok(!env.some((l) => l.startsWith('PAPERLESS_DBHOST')), 'SQLite: no database host');
  assert.ok(env.includes('DJANGO_SETTINGS_MODULE=webship_paperless_settings') && env.includes('PYTHONPATH=/usr/local/share/webship'), 'https: the app\'s settings with its cookies Secure');
  assert.ok(fs.existsSync(path.join(own, 'webship_paperless_settings.py')), 'the settings file in the project');
  const compose = fs.readFileSync(path.join(dir, '.ddev', 'docker-compose.paperless-ngx.yaml'), 'utf8');
  assert.ok(compose.includes(`image: ${IMAGE}`));
  assert.ok(compose.includes(`image: ${REDIS}`), 'Redis by digest beside it');
  assert.match(compose, /env_file:\n {6}- \.\.\/\.webship-paperless\/paperless\.env/);
  assert.match(compose, /- \.\.\/\.webship-paperless\/data:\/usr\/src\/paperless\/data/);
  assert.match(compose, /paperless-ngx-admin\.py:\/usr\/local\/share\/webship\/paperless-ngx-admin\.py:ro/);
  assert.match(compose, /webship_paperless_settings\.py:\/usr\/local\/share\/webship\/webship_paperless_settings\.py:ro/);
  assert.doesNotMatch(compose, /- db$/m, 'no database to wait for');
  const nginx = fs.readFileSync(path.join(dir, '.ddev', 'nginx_full', 'nginx-site.conf'), 'utf8');
  assert.match(nginx, /proxy_pass http:\/\/paperless:8000;/);
  assert.match(nginx, /proxy_set_header Upgrade \$http_upgrade;/, 'its live updates over a WebSocket');
  assert.doesNotMatch(nginx, /ddev-generated/);
  assert.match(r.calls, /ddev config --project-type=php --docroot= --omit-containers=db --project-name=pn2 --auto[\s\S]*ddev start -y\n[\s\S]*healthy /);
  assert.match(r.calls, /^rt_memory paperless 1280m\nrt_memory web 512m\nrt_memory redis 64m$/m, 'the app, DDEV\'s web container and Redis capped through the core');
  assert.match(r.calls, /^docker exec -i -u paperless -w \/usr\/src\/paperless\/src ddev-pn2-paperless python3 manage\.py shell/m, 'the admin made through the app\'s own shell');
  assert.match(fs.readFileSync(`${r.dir}/calls.log.input`, 'utf8'), /^admin\nadmin\n/);
});

test('with --database postgresql: the project\'s PostgreSQL 17, the app told where it is, the database capped', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash(`${HEALTHY} paperless_ngx_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'pn3', INSTALL: 'yes', DATABASE: 'postgresql' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  const own = path.join(root, 'dev', 'pn3', '.webship-paperless');
  assert.strictEqual(fs.readFileSync(path.join(own, 'database'), 'utf8').trim(), 'postgresql');
  const env = fs.readFileSync(path.join(own, 'paperless.env'), 'utf8').split('\n');
  for (const line of ['PAPERLESS_DBENGINE=postgresql', 'PAPERLESS_DBHOST=db', 'PAPERLESS_DBNAME=db', 'PAPERLESS_DBUSER=db', 'PAPERLESS_DBPASS=db']) assert.ok(env.includes(line), line);
  assert.match(r.calls, /ddev config --project-type=php --docroot= --database=postgres:17 --project-name=pn3 --auto/);
  assert.match(r.calls, /^rt_memory redis 64m\nrt_memory db 384m$/m);
  assert.match(fs.readFileSync(path.join(root, 'dev', 'pn3', '.ddev', 'docker-compose.paperless-ngx.yaml'), 'utf8'), /depends_on:\n {6}- redis\n {6}- db\n/);
  assert.match(r.stdout, /with the project's PostgreSQL 17/);
});

test('an older Workspace, without the core\'s memory limit or its own services: said, before anything is made', () => {
  const { root, scripts } = workspace('drupal');
  for (const fn of ['rt_memory', 'rt_service']) {
    const r = bash(`unset -f ${fn} ; paperless_ngx_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'pn6' });
    assert.strictEqual(r.status, 1);
    assert.match(r.stdout, /needs Webship Workspace 1\.0\.60 or newer/);
    assert.doesNotMatch(r.calls, /ddev config/);
  }
});

test('a bad name, an unproven runtime or another database stop the build before anything is made', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash('paperless_ngx_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'Bad_Name' });
  assert.strictEqual(r.status, 1);
  assert.doesNotMatch(r.calls, /drop_database|ddev config/);
  const l = bash('runtime_of() { echo lando ; } ; paperless_ngx_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'pn4' });
  assert.match(l.stdout, /not proven for it yet/);
  const d = bash('paperless_ngx_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'pn4', DATABASE: 'mysql' });
  assert.strictEqual(d.status, 1);
  assert.match(d.stdout, /--database takes sqlite \(the default\) or postgresql/);
  assert.doesNotMatch(d.calls, /ddev config/);
});

for (const rt of ['docker', 'podman', 'kubernetes']) {
  test(`on ${rt}: the image as the stack, Redis a service of the project's own, the migrations and every part in the serve line, the admin through the runtime's exec`, () => {
    const { root, scripts } = workspace('drupal');
    const stubs = `runtime_of() { echo ${rt} ; } ; rt_url() { echo http://127.0.0.1:8600 ; } ; rt_claim() { echo "rt_claim $*" >> "$LOG" ; } ; rt_stack() { echo "rt_stack $*" >> "$LOG" ; } ; rt_serve() { echo "rt_serve $*" >> "$LOG" ; } ; rt_web_build() { echo "rt_web_build $1: $(grep -v '^#' | tr '\\n' ' ')" >> "$LOG" ; } ;`;
    const r = bash(`${stubs} ${HEALTHY} paperless_ngx_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'pn5', INSTALL: 'yes' });
    assert.strictEqual(r.status, 0, r.stdout + r.stderr);
    assert.match(r.calls, /ddev config --project-type=generic --webserver-type=generic --docroot= --omit-containers=db --project-name=pn5/);
    assert.match(r.calls, /^rt_claim paperless-ngx$/m);
    assert.ok(r.calls.includes(`rt_stack image ${IMAGE}\n`));
    assert.ok(r.calls.includes(`rt_service redis ${REDIS} --port 6379\n`));
    assert.match(r.calls, /^rt_web_build paperless-ngx: ENTRYPOINT \[\] $/m, 'the image\'s /init cleared: the serve line starts the parts');
    const serve = r.calls.split('\n').find((l) => l.startsWith('rt_serve ')) as string;
    assert.match(serve, /^rt_serve 8000 set -a ; \. \.\/\.webship-paperless\/paperless\.env ; set \+a ; cd \/usr\/src\/paperless\/src && python3 manage\.py migrate --skip-checks --no-input && \{ /);
    for (const part of ['celery --skip-checks --app paperless worker', 'celery --skip-checks --app paperless beat', 'manage.py document_consumer --skip-checks', 'exec granian --interface asginl --ws']) {
      assert.ok(serve.includes(part), `the serve line starts ${part}`);
    }
    assert.match(r.calls, /^rt_memory web 1280m\nrt_memory mail 128m\nrt_memory redis 64m$/m, 'the app, the stack\'s mail catcher and Redis capped');
    assert.match(r.calls, /^ddev exec set -a ; \. \/var\/www\/html\/\.webship-paperless\/paperless\.env ; set \+a ; cd \/usr\/src\/paperless\/src && python3 manage\.py shell -c "exec\(open\('\/var\/www\/html\/\.webship-paperless\/paperless-ngx-admin\.py'\)\.read\(\)\)"$/m, 'the admin through the runtime layer\'s exec');
    const env = fs.readFileSync(path.join(root, 'dev', 'pn5', '.webship-paperless', 'paperless.env'), 'utf8');
    assert.match(env, /^PAPERLESS_URL=http:\/\/127\.0\.0\.1:8600$/m);
    assert.match(env, /^PAPERLESS_ALLOWED_HOSTS=127\.0\.0\.1,127\.0\.0\.1,localhost$/m, 'the address\'s host and the container\'s own, for the runtime\'s probe');
    assert.match(env, /^PAPERLESS_DATA_DIR=\/var\/www\/html\/\.webship-paperless\/data$/m, 'the app\'s folders in the project');
    assert.doesNotMatch(env, /^USERMAP_UID=/m, 'the stack runs it as its own user');
    assert.doesNotMatch(env, /^DJANGO_SETTINGS_MODULE=/m, 'plain http: no Secure cookie (it would never come back)');
    assert.doesNotMatch(r.calls + r.stdout, /ddev\.site/);
  });
}

test('the settings file only adds the two cookie flags to the app\'s own settings', () => {
  const py = read('scripts/webship_paperless_settings.py');
  assert.match(py, /^import paperless\.settings as _app$/m);
  assert.match(py, /if name\.isupper\(\)/, 'every upper-case setting, the private ones too (import * would leave them out)');
  const lines = py.split('\n').filter((l) => /^[A-Z_]+ = /.test(l));
  assert.deepStrictEqual(lines, ['SESSION_COOKIE_SECURE = True', 'CSRF_COOKIE_SECURE = True']);
});

test('the first feature names no platform in the words of a step', () => {
  const lines = read('testing/site.feature').split('\n').filter((l) => /^\s*(Given|When|Then|And|But) /.test(l));
  assert.ok(lines.length >= 6);
  for (const s of lines) assert.doesNotMatch(s, /paperless|django|python/i, s);
});
