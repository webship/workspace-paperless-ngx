---
name: paperless-ngx-scenarios
description: The phrases of the step pack for Paperless-ngx (@webship-js/paperless-ngx-steps) for webship-js scenarios of a Paperless-ngx project built in the container-based Webship Workspace (DDEV by default) with cmd-paperless-ngx-project.sh — signing in as the admin or another user, what the menu offers and the pages refused, the dashboard's inbox, the document list filtered, searched, sorted and shown as a table or cards, tags added and taken, a document opened, edited with the unsaved-changes warning, its notes and content, a document uploaded and deleted for good, dark mode. Use when writing or fixing a feature for such a project, or when a step about the document archive does not match.
---

# Scenarios for a Paperless-ngx project

A person signs in, uploads a paper, finds it again by its words or its filing, opens it, notes something on it, and
keeps an edit from being lost by mistake. The pack's phrases say "the document archive", never the platform's name.
The workspace is container-based (DDEV by default). The examples are whole features: `examples/session.feature` (the
admin's session, dark mode) and `examples/documents.feature` (a document uploaded, found, noted and deleted for good,
the unsaved-changes warning) and `examples/list.feature` (a document found by its title, in a table and in cards).

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Paperless-ngx.** Start with `ch10-authentication-authorization.md` (signing in, a user who may see less),
  `ch06-form-testing-recipes.md` (a document's form, typed key by key), `ch08-modal-dialog-testing.md` (the unsaved-changes
  warning and the confirmations) and `ch07-waiting-dynamic-content.md` (a list that settles, an upload consumed later).

## Keeping a suite green

- The admin is "admin"; its password is read from `.webship-paperless/admin-password` (the testing setup names the
  file). Never write a password into a feature.
- A new project has no documents: a scenario uploads its own (a file of the project, named from the project's folder);
  every document it uploads is deleted for good at its end, every note it adds deleted, every tag it changes put back.
- A document is named by its exact title; an upload takes its file's name without the extension. A title two documents
  share is refused: give each document its own.
- The document's form counts a change only from keys: the edit steps type key by key, so a change shows as ready to
  save and the archive warns of it on close.
- A scenario tagged `@v35` needs Paperless-ngx 3.5 or later (notes in Markdown, shown formatted); on an earlier archive
  it is skipped by name.

## The phrases

40 step definitions; each has five examples in its JSDoc block.

### `paperless-session.steps.js` (7)

- `Given I am signed in to the document archive as its admin`
- `Given I am signed in to the document archive as "<user>"`
- `When I sign out of the document archive`
- `Then I should be signed out of the document archive`
- `Then the document archive's menu should offer "<item>"` / `should not offer`
- `Then the document archive should not let me open its "<page>" page`
- `Then the document archive's cookies should be safe for its scheme` (Secure on https)

### `paperless-documents.steps.js` (13)

- `Then the dashboard should count <n> documents in the inbox`
- `When I follow the inbox count on the dashboard`
- `When I filter the documents by the tag "<name>"` (or `the correspondent`, `the document type`)
- `When I reset the document filters`
- `When I search the documents for "<text>"` (optionally `in their titles`)
- `Then the document list should count <n> documents`
- `Then the document list should show "<title>"` / `should not show`
- `When I sort the documents by "<field>"` (optionally `from last to first`)
- `Then the document list should show "<A>" before "<B>"`
- `When I show the documents as a table` (or `small cards`, `large cards`)
- `Then the documents should be shown as a table` (or `small cards`, `large cards`)
- `When I add the tag "<tag>" to the documents "<A>" and "<B>"` / `When I remove the tag "<tag>" from the document "<A>"`
- `Then the document "<title>" should have the tag "<tag>"` / `should not have`

### `paperless-document.steps.js` (20)

- `When I open the document "<title>"`
- `When I open the "<tab>" tab of the document`
- `Then the "<tab>" tab of the document should be selected`
- `When I change the document's title to "<title>"`
- `Then the document's changes should be ready to save` / `should not be`
- `When I close the document`
- `Then the document archive should warn me of unsaved changes`
- `When I keep editing`
- `When I discard the document's changes`
- `Then the document's title should be "<title>"`
- `When I add the note "<text>" to the document`
- `When I delete the note "<text>" of the document`
- `Then the document should have <n> notes`
- `Then the document's notes should show "<words>" in bold` (3.5 and later)
- `Then the document's content should read "<text>"`
- `When I upload the document "<file>" to the document archive`
- `Then the document archive should have a document "<title>"` / `should not have`
- `When I delete the document "<title>" for good`
- `When I turn dark mode on in the document archive's settings` (or `off`)
- `Then the document archive should be shown in dark mode` (or `light mode`, `the system's colours`)
