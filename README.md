<p align="center"><img src="https://raw.githubusercontent.com/webship/workspace-paperless-ngx/1.0.x/assets/logo.svg" alt="Paperless-ngx logo: this plugin supports Paperless-ngx" width="96"></p>

# @webship.co/workspace-paperless-ngx

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-paperless-ngx) · [GitHub](https://github.com/webship/workspace-paperless-ngx) · [Issues](https://github.com/webship/workspace-paperless-ngx/issues) · [Releases](https://github.com/webship/workspace-paperless-ngx/releases) · [Docs](https://webship.co/docs/webship-workspace/1.0.x/plugins/paperless-ngx) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Paperless-ngx for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that runs
Paperless-ngx (the archive that reads, files and finds a person's documents) from its official image, with Redis and
its own SQLite database, or the project's PostgreSQL; the [step pack for Paperless-ngx](https://github.com/webship/paperless-ngx-steps)
wired into the testing setup of such a project; and its AI items (two agents, a skill, a command and two prompts for
building and testing Paperless-ngx projects), each listed in the workspace folder of its kind.

- **Paperless-ngx from GHCR, by digest:**

  | Release | Image |
  | --- | --- |
  | 3.5.1 | `ghcr.io/paperless-ngx/paperless-ngx@sha256:8508853b8a0f8394074260957d0be186c8c64f346973b24a7583de4580f306b9` |

  with Redis 8.4.9 (`docker.io/library/redis@sha256:c64b96d6536e15e0ab770ad32fd52e8022ba87cd2c3bcc97c031e50a75176ad3`),
  its task broker.
- **SQLite by default, PostgreSQL when you ask for it.** The default (`--database sqlite`) is Paperless-ngx's own
  SQLite file in the project's folder, and the project has no database container: light, and enough for a person's or
  a small team's papers. For a real site, `--database postgresql` gives it the project's PostgreSQL 17 (the core's own,
  db/db/db): the row's Backup and Restore dump and load it as for any project, and the
  [PostgreSQL plugin](https://github.com/webship/workspace-postgresql) of the core's database family adds its DATABASE
  menu (console, tables, exports, imports) to the row.
- **The documents in the project's folder.** `.webship-paperless/data/` (the SQLite file and the search index),
  `media/` (the documents and their thumbnails), `consume/` (a file put there is consumed) and `export/`: the row's
  Backup archives them with the folder.
- **The admin from a file.** At the first start the plugin makes the admin ("admin") through the app's own Django
  shell, its password read on the input from `.webship-paperless/admin-password` (0600): never on a command line, and
  never in the app's environment (the image's own `PAPERLESS_ADMIN_PASSWORD` is not used).
- **One process each.** One web server worker, one task worker, one thread: Paperless-ngx's web server, task worker,
  scheduler and consumer rest near 660 MiB together, and touch 1 GB while the first start runs the migrations.
- **Every container capped** through the core's runtime layer: Paperless-ngx 1280 MB, Redis 64 MB, PostgreSQL 384 MB
  when the project has it, and DDEV's web container 512 MB on DDEV or the stack's mail catcher 128 MB elsewhere.
- **On DDEV,** Paperless-ngx and Redis run as services of the project (`.ddev/docker-compose.paperless-ngx.yaml`; the
  image's own `/init` starts its parts, as its user mapped to yours), and DDEV's nginx sends the project's address to it
  (the plugin's own `.ddev/nginx_full/nginx-site.conf`: the scheme in `X-Forwarded-Proto`, and the WebSocket of its live
  updates).
- **On Docker Compose, Podman and Kubernetes,** the image is the runtime layer's generic stack (its web container),
  Redis a service of the project's own (`rt_service`), and the server runs what the image's `/init` would: the
  migrations, then the task worker, the scheduler and the consumer beside the web server, as the stack's user.

### A newer release

The builder pins one release, in one place: `PAPERLESS_NGX_IMAGE` in `scripts/functions/fun-paperless-ngx.sh`. To take
a newer one: read its digest (`docker buildx imagetools inspect ghcr.io/paperless-ngx/paperless-ngx:<version>`), put it
and its name there (and in the step pack's demo), and run the proofs of the Runtimes table again.

## Security

- **Secure cookies on https.** Behind DDEV's router (or any TLS proxy) Paperless-ngx would send its session and CSRF
  cookies without Secure: it reads `PAPERLESS_PROXY_SSL_HEADER` and `PAPERLESS_USE_X_FORWARD_HOST` from its environment,
  but no setting for Django's `SESSION_COOKIE_SECURE` or `CSRF_COOKIE_SECURE`. For an https address the builder points
  `DJANGO_SETTINGS_MODULE` at `webship_paperless_settings.py` (in `.webship-paperless/`, mounted read-only on DDEV):
  the app's own settings, plus those two flags. On a plain-http address (Docker Compose, Podman and Kubernetes on this
  machine) the cookies stay without Secure, which is right: a Secure cookie never comes back over http. The session
  cookie is HttpOnly and both are SameSite=Lax, the app's own defaults; the CSRF cookie is not HttpOnly on purpose (the
  app's page reads it). The first feature checks it: `Then the document archive's cookies should be safe for its scheme`.
- **Passwords** only in 0600 files of the project's folder, given to the app's shell on its input.

## Licence of the platform

Paperless-ngx is GPL-3.0. The plugin carries no code of it: the image comes from GHCR, and the plugin's own scripts
only start it and make its users through its own shell.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require paperless-ngx --with-needs     # npm install into the dashboard
bash core/scripts/plugins.sh --activate paperless-ngx --with-needs    # plugins.paperless-ngx in settings.yml
bash core/scripts/plugins.sh --install paperless-ngx                  # the builder, functions, args, AI items
bash core/scripts/plugins.sh --configure paperless-ngx                # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require paperless-ngx --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page. For `--database postgresql` with the
DATABASE menu, add the PostgreSQL plugin the same way (`postgresql`).

| What | Lands in |
| --- | --- |
| `cmd-paperless-ngx-project.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `paperless-ngx-builder`, `paperless-ngx-tester` | `ai-agents/` |
| The skill `paperless-ngx-scenarios` | `ai-skills/` |
| The command `/paperless-ngx-test` | `ai-commands/` |
| The prompts `paperless-ngx-build-and-test`, `paperless-ngx-scenarios-for-a-project` | `ai-prompts/` |

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there).
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its items are placed in.
- Webship Workspace 1.0.60 or newer: the containers are capped through the core's runtime layer (`rt_memory`), and
  Redis is a service of the project's own off DDEV (`rt_service`). An older workspace is told so before anything is
  made.

The PostgreSQL plugin is not needed: `--database postgresql` works without it (the core backs the database up); it
only adds the DATABASE menu.

Everything Paperless-ngx does runs in its containers, through the container tool the workspace already needs.

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-paperless-ngx-project.sh` | The builder, in the Build list as **Paperless-ngx (a document archive)** |
| `scripts/functions/fun-paperless-ngx.sh` | The bash functions behind it; the names the core's tools look for (`set_paperless_ngx_users`, `add_paperless_ngx_users`, `cancel_paperless_ngx_users`, `testing_configure_paperless_ngx`, `paperless_ngx_is_project`) |
| `scripts/args/arg-paperless-ngx.sh` | Its argparse (`--runtime`, `--database`, `--install`, `--launch`); the Build form draws the builder's flags from it |
| `scripts/paperless-ngx-admin.py` | Makes, sets again or removes a user, through the app's own Django shell, its password on the input |
| `scripts/webship_paperless_settings.py` | The app's own settings with its session and CSRF cookies Secure, for an https address |
| `testing/site.feature` | The first feature a project gets when testing is set up |
| `ai/` | The agents, the skill, the command and the prompts |
| `src/index.ts` | `register(api)`: what the assistant is told about Paperless-ngx here |
| `features/paperless-ngx.feature`, `features/paperless-ngx-runtimes.feature` | Scenarios for the dashboard's own browser suite |

## Users and roles

None yet: the plugin makes no test account today.

More roles: planned (`admin`, `reader`).

Roles as Paperless-ngx documents them: https://docs.paperless-ngx.com/usage/#permissions

## The commands

### Build and serve

```bash
cd ~/workspace/dev
bash cmd-paperless-ngx-project.sh papers --install                         # Paperless-ngx 3.5.1 with its own SQLite, at https://papers.ddev.site
bash cmd-paperless-ngx-project.sh papers --install --database postgresql   # with the project's PostgreSQL 17
bash cmd-paperless-ngx-project.sh papers --install --runtime docker        # on Docker Compose (or podman, kubernetes)
```

The builder deletes a project of the same name first. The project's folder holds `.webship-paperless/` (0700):
`paperless.env` (the app's settings and secret, 0600), `admin-password` (0600), `app-secret` (0600),
`paperless-ngx-admin.py`, `webship_paperless_settings.py` (Secure cookies on https), `database`, and the app's folders.

### Backup and restore

With SQLite the project has no database container: the row's Backup archives the folder, the SQLite file and the
documents in it, and says there is no database to dump. With PostgreSQL the Backup also dumps the database with the
core's own PostgreSQL dump, and Restore loads it back.

### Test a project

```bash
bash cmd-tools-testing.sh papers          # webship-js, the step pack, the admin and the file of its password, a first feature
bash cmd-tools-testing.sh papers --run
```

The testing hook (`testing_configure_paperless_ngx`) adds `@webship-js/paperless-ngx-steps` to the project's
`package.json`, its step definitions to `cucumber.js` after webship-js's own, the project's address as the launch URL,
the admin's name and the path of the project's password file (read at the run, never written into `cucumber.js`), and
`tests/features/site.feature`.

### Runtimes

| Runtime | The address | Proven with this builder |
| --- | --- | --- |
| DDEV (the default) | `https://<name>.ddev.site` | Yes, on SQLite and on PostgreSQL: each built from nothing with `--install` in 72–74 s; the step pack 3/3 (`not @demo`); the testing hook, its first feature 2/2 twice; the viewer made, signed in (it sees Documents, not Users & Groups or Workflows) and removed; a backup (SQLite: the folder, with the database and documents; PostgreSQL: the folder and the core's dump, and the PostgreSQL plugin's `--info` and `--tables` on it); a stop (10.7 s) and start (42–44 s), the admin signing in after it. memory.peak through the suite: Paperless-ngx 982 MiB of 1280 MiB (SQLite) and 844 MiB (PostgreSQL), PostgreSQL 151 MiB of 384 MiB, Redis 43 MiB of 64 MiB, DDEV's web 502 MiB of 512 MiB (its page cache: 52 MiB of it in use, no `max` event) |
| Docker Compose (`--runtime docker`) | `http://127.0.0.1:<port>` | Yes: the admin made through `ddev exec`, the step pack 3/3 twice, the viewer made and removed, a backup restored (the admin signs in after it), a stop (2.0 s) and start; memory.peak: Paperless-ngx 805 MiB of 1280 MiB, Redis 16 MiB of 64 MiB, the mail catcher 19 MiB of 128 MiB |
| Podman (`--runtime podman`) | `http://127.0.0.1:<port>` | Yes: the same; a stop in 2.4 s; memory.peak: Paperless-ngx 888 MiB of 1280 MiB, Redis 45 MiB of 64 MiB, the mail catcher 37 MiB of 128 MiB |
| Kubernetes (`--runtime kubernetes`) | `http://<node address>:<NodePort>` | Yes (kind, its node capped at 3500 MB): the admin made through the web pod, the step pack 3/3, the viewer made and removed, a backup restored (the admin signs in after it), a stop (0.1 s) and start; no error in the app's log; memory.peak: Paperless-ngx 985 MiB of 1280 MiB, Redis 47 MiB of 64 MiB, the mail catcher 37 MiB of 128 MiB |

Each proof ran Paperless-ngx 3.5.1 on core 1.0.66, the step pack's `not @demo` lane (the admin's session, an upload
read and deleted for good, dark mode) from this machine against the project's address, with no OOM kill
(`journalctl -k`) in any.

On Kubernetes the address is plain http on the node's address, an origin the browser does not trust: it says in its
console that it ignores the archive's Cross-Origin-Opener-Policy header (18 such lines in the proof, and nothing else).
A suite that fails on the browser's errors there lists that message in webship-js's `javascript.ignore`; the proof ran
with the errors reported (`WEBSHIP_JS_ERROR_MODE=warn`).

Lando and Docksal are runtimes of the workspace too, not proven with this builder yet: it says so and stops, before
anything is made.

### Users

`cmd-tools-add-users.sh <name> paperless-ngx` (or `paperless_ngx`, as the dashboard's Users verbs give it) makes the user `webship-viewer`: it may view the documents, their tags,
correspondents, document types, storage paths and saved views, and its own UI settings, and change nothing else. Its
password is in `.webship-paperless/webship-viewer-password` (0600, never shown); `cmd-tools-cancel-users.sh <name>
paperless-ngx` removes it and its file.

## The AI items

| Item | Kind | What it is for |
| --- | --- | --- |
| `paperless-ngx-builder` | agent | Builds and keeps Paperless-ngx projects: their database, users, documents, backups |
| `paperless-ngx-tester` | agent | Writes and runs scenarios with the step pack |
| `paperless-ngx-scenarios` | skill | The step pack's phrases, the rules that keep a suite green, three example features |
| `/paperless-ngx-test <project>` | command | Sets the pack up when missing, matches every step, runs, reports |
| `paperless-ngx-build-and-test` | prompt | Builds a Paperless-ngx project and proves it |
| `paperless-ngx-scenarios-for-a-project` | prompt | Writes and runs scenarios for its documents and people |

Every item says the workspace is container-based (DDEV by default), and the agents and the skill send the reader to
the book *Automated Functional Testing Recipes* first.

```gherkin
Feature: A receipt filed and found

  Scenario: A receipt uploaded, found by its words, and deleted for good
    Given I am signed in to the document archive as its admin
    When I upload the document "tests/files/receipt-netting.pdf" to the document archive
    And I search the documents for "netting"
    Then the document list should show "receipt-netting"
    When I delete the document "receipt-netting" for good
    Then the document archive should not have a document "receipt-netting"
```

## Develop it

```bash
npm install
npm test        # builds, then the unit tests: the manifest, the scripts, the AI items, the needs
npm run lint    # the TypeScript compiler, no output
```

CI runs the same on Node.js 24 and 26, checks that every shell script parses, and runs the plugin's webship-js
features against a dashboard with the plugin installed (`featuresSite`:
`cmd-paperless-ngx-project.sh ci-paperless --install --runtime docker`).

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.

## License

ISC (see `LICENSE`). The package carries no code of Paperless-ngx.

## Logo

The Paperless-ngx logo in this README comes from Simple Icons 16.37.0, filled with the colour the set lists for the
brand; the set is CC0-1.0. The Paperless-ngx name and logo are their owner's; this plugin is not affiliated with or
endorsed by them.

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.
