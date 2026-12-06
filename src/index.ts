/**
 * Paperless-ngx for Webship Workspace: a plugin for Paperless-ngx, the archive that reads, files and finds a person's
 * documents.
 *
 * What the package carries is placed by the installer from the manifest: the builder in the sites folders, its
 * functions, argparse and machine files (the script that makes or removes a user through the app, a first feature)
 * under core/scripts/plugins/paperless-ngx/, and its AI items (ai/) in the AI folders. The builder runs Paperless-ngx
 * from its official image on GHCR by digest, with Redis as its task broker and its own SQLite database (or, with
 * --database postgresql, the project's PostgreSQL: the core's own, its backup the core's dump). The step pack
 * (@webship-js/paperless-ngx-steps) goes into the testing setup of such a project with the core's
 * `cmd-tools-testing.sh <project>`. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/** The plugin's name; its functions take it with _ for - (paperless_ngx_build). */
export const PLATFORM = 'paperless-ngx';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-paperless-ngx-project.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['paperless-ngx-builder', 'paperless-ngx-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['paperless-ngx-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['paperless-ngx-test'];

/** The prompts the installer places in the AI Prompts folder: whole launch commands for a new session. */
export const PROMPTS = ['paperless-ngx-build-and-test', 'paperless-ngx-scenarios-for-a-project'];

/** What the assistant is told about Paperless-ngx in this workspace. */
export function assistantContext(): string {
  return [
    'Paperless-ngx (a plugin, @webship.co/workspace-paperless-ngx): its builder runs Paperless-ngx 3.5.1 from its official image on GHCR',
    'by digest, with Redis as its task broker, with `bash cmd-paperless-ngx-project.sh <name> --install` from a sites folder (dev, test,',
    'sandboxes, demos), at https://<name>.ddev.site. Its database is its own SQLite file in the project\'s folder by default (the project has',
    'no database container); `--database postgresql` gives it the project\'s PostgreSQL 17 instead, which the core backs up and the',
    'PostgreSQL plugin\'s DATABASE menu works on. The documents, thumbnails and index are in the project\'s folder (.webship-paperless/), so',
    'the row\'s Backup archives them. The admin "admin" is made at the first start, its password in <project>/.webship-paperless/admin-password.',
    'On DDEV Paperless-ngx runs as a service of the project and DDEV\'s nginx sends the project\'s address to it; `--runtime docker`, `podman`',
    'or `kubernetes` builds it there instead. `bash cmd-tools-add-users.sh <name> paperless-ngx` makes the user webship-viewer (it may view the',
    'documents and change nothing; its password in .webship-paperless/). `bash cmd-tools-testing.sh <name>` sets up webship-js with the step',
    'pack @webship-js/paperless-ngx-steps: its steps sign in, filter, search, sort and tag documents, open one, edit its title with the',
    'unsaved-changes warning, add notes, upload a document and delete one for good (by its exact title), and put back what a scenario changed.',
    `For building or fixing a Paperless-ngx project, hand over to the agent \`${AGENTS[0]}\`; for testing one, to \`${AGENTS[1]}\`.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <project>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Never print or paste a password, a session cookie or a CSRF token.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
