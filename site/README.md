# LiveNiro website

The site at <https://kairo-2081.github.io/LiveNiro/>, deployed by
[`.github/workflows/pages.yml`](../.github/workflows/pages.yml) on every push to
`main` that touches `site/` or `docs/media/`. The workflow copies `docs/media/`
in as `media-docs/` and the README logo in as `logo.png`, so the site shows the
same recordings as the README without keeping a second copy.

| Page | What it is |
| --- | --- |
| `index.html` | Home: what LiveNiro is, the two choices (Use it, Contribute), stacks, showcase, contributors |
| `use.html` | How to add LiveNiro to a repo, what you get, supported stacks, common problems |
| `contribute.html` | How to help, live good-first-issues, where the code lives, what contributors get |

## Adding a video to the showcase

1. Put the MP4 in `site/media/` (720p or smaller, a few MB) and a JPG poster
   next to it.
2. Add an entry to [`data/videos.json`](./data/videos.json): `title`, `note`,
   `src`, `poster`.

## Thanking a contributor

The contributors wall is loaded from GitHub's API. To add the line shown under
someone's name, add their GitHub login and one sentence about what they did to
[`data/shoutouts.json`](./data/shoutouts.json).

## Previewing it locally

```bash
mkdir -p /tmp/site && cp -r site/. /tmp/site/ && cp -r docs/media /tmp/site/media-docs \
  && cp .github/assets/readme/liveniro-logo.png /tmp/site/logo.png
python3 -m http.server -d /tmp/site 8000
```

Fonts: Anek Latin and JetBrains Mono, both under the SIL Open Font License
(see `fonts/`).
