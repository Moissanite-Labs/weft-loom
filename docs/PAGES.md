# Public showcase site

`docs/pages/` holds a static site of eight research stories taken from merged records. It is written for GitHub Pages at `https://moissanite-labs.github.io/weft-loom/`.

**Status: proposal, not published.** GitHub Pages is off for this repository, and nothing here turns it on. The workflow below is text in this file. It is not in `.github/workflows/`.

## What is where

| Path | Contents |
|---|---|
| `docs/pages/` | The site, exactly as it would be served. Plain HTML, CSS and JavaScript with no build step. |
| `docs/pages/share.png` | The 1200 by 630 share card. |
| `docs/pages-tools/showcase.py` | Checks the site against the records. Not published. |
| `docs/inkling2-mini-setup/` | An existing document. Not part of the site. |

Preview it under the same path GitHub Pages would use:

```bash
mkdir -p /tmp/pages && ln -sfn "$PWD/docs/pages" /tmp/pages/weft-loom && python3 -m http.server 8000 --bind 127.0.0.1 --directory /tmp/pages
```

Then open `http://127.0.0.1:8000/weft-loom/`.

## Keeping it true to the records

```bash
python3 -B docs/pages-tools/showcase.py check
```

The check recomputes every chart table and the cloth on the front page from committed records. It also checks local links, anchors, repository paths and share metadata. It does not read the numbers in running text, so compare those by hand when a record changes.

If a record behind the cloth changes, rebuild it. The share card is a screenshot of the same cloth and needs replacing by hand.

```bash
python3 -B docs/pages-tools/showcase.py build
```

## Why not publish `main` and `/docs`

GitHub's branch setting can serve only the root or `/docs`. Here `/docs` already holds `inkling2-mini-setup/`. Choosing it would publish that folder too, run everything through Jekyll, and put the site at `/weft-loom/pages/` instead of `/weft-loom/`. A workflow can upload `docs/pages/` alone.

## Proposed workflow

To adopt it, an owner saves this as `.github/workflows/pages.yml` in a separate pull request. The commit hashes were the latest releases on 1 January 2027. Check them again first.

```yaml
name: pages

on:
  push:
    branches: [main]
    paths: ["docs/pages/**"]
  workflow_dispatch:

permissions:
  contents: read

concurrency:
  group: pages
  cancel-in-progress: false

jobs:
  deploy:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      pages: write
      id-token: write
    environment:
      name: github-pages
      url: ${{ steps.deployment.outputs.page_url }}
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      - run: python3 -B docs/pages-tools/showcase.py check
      - uses: actions/configure-pages@45bfe0192ca1faeb007ade9deae92b16b8254a0d # v6.0.0
      - uses: actions/upload-pages-artifact@184611a949513b20f61dfa428290541c8711cfdf # v5.0.1
        with:
          path: docs/pages
      - id: deployment
        uses: actions/deploy-pages@368f82528645a54fb793d4d04e342629a3f51346 # v5.0.1
```

It needs no secrets. The workflow has not been run.

## Steps for an owner

1. In **Settings, Pages**, set **Source** to **GitHub Actions**.
2. Merge the workflow.
3. Open the site and test the share card with a link preview.

If the organisation uses a custom Pages domain, the address will differ. Change `BASE_URL` in `showcase.py` and the absolute addresses in the HTML before publishing.

To take the site down, choose **Unpublish site** in the same settings page and disable the workflow.

## What this leaves alone

The site uses no Cloudflare resource and shares no file, route or workflow with the existing Workers. ML Weft and its deployment are unaffected whether or not this is published.
