# Contributing to LiveNiro

Thanks for helping. There are two ways in, and both count.

## Test it on your own project

This is the most useful thing you can do. LiveNiro only knows the projects it
has seen, and the old ones are the best tests: a first-year game, an OOP lab
app, a course project with a strange folder layout.

1. Add the action to the project, as in the [Quick start](./README.md#quick-start).
   A fork of someone else's project works too.
2. Push and open the **Actions** tab.
3. Whatever happens, tell us in an issue:
   - **It worked:** add a link to the run or the README. That one is worth a
     Showcase entry.
   - **It failed or recorded the wrong thing:** open a
     [bug report](https://github.com/Kairo-2081/LiveNiro/issues/new?template=bug.yml)
     with the repo link (or the stack and the build files), the run link, and
     what you expected to see.

A project LiveNiro can't figure out is not your mistake. It is the report we
want.

## Change the code

LiveNiro is a composite GitHub Action written in Bash, with a little Python
(the Run live launcher) and the browser viewer from noVNC.

| Where | What lives there |
| --- | --- |
| [`action.yml`](./action.yml) | Inputs, caching, the commit of the GIF and README |
| [`src/liveniro.sh`](./src/liveniro.sh) | The main run: detect, set up, build, start, record |
| [`src/lib/detect.sh`](./src/lib/detect.sh) | Picks a stack from the files in the project |
| [`src/stacks/`](./src/stacks) | One file per stack |
| [`src/lib/input.sh`](./src/lib/input.sh) | The input script commands (`wait`, `click`, `key`, `hold`, `type`, …) |
| [`src/lib/record.sh`](./src/lib/record.sh) | ffmpeg recording and GIF encoding |
| [`live/`](./live) | The Run live launcher, the session image and the Caddy config |
| [`test/fixtures/`](./test/fixtures) | Small apps the self-test records on every change |
| [`.github/workflows/self-test.yml`](./.github/workflows/self-test.yml) | One job per fixture, plus the showcase projects |

### Run it on your machine

Any Ubuntu or Debian machine, or WSL on Windows:

```bash
sudo apt-get install xvfb ffmpeg xdotool x11-utils
git clone https://github.com/<you>/LiveNiro ~/liveniro
cd ~/liveniro/test/fixtures/pygame-bouncer
LN_DURATION=6 LN_ACTIONS=$'wait 0.5\nhold Left 1.5' bash ~/liveniro/src/liveniro.sh
```

Every action input has an `LN_` variable (`LN_STACK`, `LN_RUN`, `LN_WINDOW`, …).
The recording lands in `.liveniro/` inside the folder you ran it from (here,
`~/liveniro/test/fixtures/pygame-bouncer/.liveniro/`).

### Add a stack

1. Copy [`src/stacks/custom.sh`](./src/stacks/custom.sh) to `src/stacks/<name>.sh`
   and fill in its three functions:
   - `stack_setup`: install what the build needs (`apt_install`, a cached SDK).
   - `stack_build`: build the project. Wrap downloads in `retry_network`.
   - `stack_run_command`: print the command that starts the app.
   [`go.sh`](./src/stacks/go.sh) and [`java.sh`](./src/stacks/java.sh) are short
   real ones to read first.
2. Add a rule to `detect.sh` that recognises the project from its files. Put it
   before any broader rule that would also match.
3. Add the smallest app that shows a window and reacts to a key or a click,
   in `test/fixtures/<name>/`.
4. Add a job for it to `self-test.yml`, next to the other fixtures.
5. Add the stack to the table in the README under **Supported stacks**.

### Pull requests

- Keep a PR to one change. A new stack with its fixture and CI job is one change.
- The self-test runs on every pull request, on GitHub's own runners. A PR can
  be merged once its **Self-test passed** check is green. If you add a job to
  `self-test.yml`, add it to that check's `needs:` list too. Fixture jobs also fail when the last frame of a
  recording is blank.
- Follow the style of the file you touch: `set -euo pipefail`-safe Bash,
  `info`/`warn`/`die` from `common.sh` for messages, and errors that say what to
  set (`die "No 'package main' found. Set 'run:'."`).
- Error messages and docs use plain words: say what happened and what to do.
- AI-assisted PRs are fine; you must be able to explain and maintain your change.
  Answer review comments yourself, and say in the PR how you tested it.

## Where to start

Issues labelled
[`good first issue`](https://github.com/Kairo-2081/LiveNiro/labels/good%20first%20issue)
are scoped so you can finish them without knowing the whole codebase. Comment
on one before you start, so two people don't build the same thing.

Questions are welcome as issues too.
