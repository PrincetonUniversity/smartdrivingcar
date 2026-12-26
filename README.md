# SmartDrivingCar Site

Static Jekyll site for Prof. Alain Kornhauser's [smartdrivingcar.com](https://smartdrivingcar.com).

## Project Structure

```
smartdrivingcar/
├── _config.yml              # Main Jekyll configuration
├── _config_local.yml        # Local development overrides
├── _config_preview.yml      # Preview/staging overrides
├── _config_prod.yml         # Production overrides
├── _includes/
│   ├── header.html          # Site header and navigation
│   ├── newsletter-citation.html # Archive "Cite this newsletter" note
│   └── footer.html          # Site footer
├── _layouts/
│   ├── default.html         # Base page layout
│   └── newsletter.html      # Newsletter issue layout
├── _newsletters/            # Newsletter collection (markdown files)
├── assets/
│   ├── css/site.css         # Main stylesheet
│   └── img/                  # Site images
├── config/
│   └── newsletter_config.yml # Newsletter processing configuration
├── example-email/           # Sample .eml files for testing
├── inbox/                   # Drop .eml files here for processing (full emails)
├── import/                  # Drop .html files here for processing (HTML body only)
├── newsletter/
│   └── index.md             # Newsletter archive listing page
├── scripts/
│   ├── import_newsletter.py # Convert .eml to Jekyll markdown
│   ├── clean_newsletter.py  # HTML cleaning utilities
│   └── process_inbox.py     # Batch process inbox emails
├── tests/                   # Unit tests for scripts
├── azure/
│   ├── functions/           # Azure Function App (newsletter processing)
│   │   ├── function_app.py  # Entry point
│   │   ├── process_newsletter.py  # HTTP handler
│   │   ├── newsletter_processor.py # Pure processing logic
│   │   └── tests/           # Function tests (27 tests)
│   ├── logic-app/           # ARM templates for Logic App workflow
│   └── deploy/              # Deploy, update, and teardown scripts
├── .github/workflows/
│   ├── build.yml            # Build and deploy to GitHub Pages
│   ├── process-newsletters.yml # Auto-process emails in inbox
│   └── receive-newsletter.yml  # Receive from Azure pipeline
├── CITATION.cff             # Repository citation (both authors)
├── index.md                 # Homepage
├── subscribe.md             # Newsletter subscription page
└── podcast/                 # Podcast content
```

## Run Locally (Docker)

Build image (only needed when Gem dependencies change):

```bash
docker build -t smartdrivingcar-site .
```

Run container, mapping port 4040 and mounting source for live edits:

```bash
docker run --rm -it -p 4040:4000 -v "$(pwd)":/site smartdrivingcar-site
```

Visit: http://localhost:4040/

### Header logo checks

The header logo is drawn inline from `_includes/logo.svg`; `assets/img/smart-driving-cars.svg` renders the same include. Its car intro plays on the first page of a browser session and again after a plain click on the logo. To see it again, click the logo, open a private window, or run `sessionStorage.removeItem('sdc-logo-intro')` in the console and reload. Systems set to reduce motion never play it.

When checking header behavior in a browser, navigate between local pages such as `/newsletter/`. `/papers/` redirects to an external site, so a script can no longer read the page after it loads.

## Deployment (GitHub Pages)

This site uses GitHub Actions for deployment instead of the default GitHub Pages build.

1. Push repository to GitHub.
2. Go to **Settings → Pages**.
3. Under **Build and deployment**, set **Source** to **GitHub Actions**.
4. The `build.yml` workflow will automatically build and deploy on push to `main`.

The publishing workflow builds the production configuration for the custom domain. Local and preview modes remain available through the Makefile.

All publishing entry points share the `pages-deploy` concurrency group and explicitly invoke the reusable deployment workflow.

## Newsletter Workflow

The supported pipeline reuses the existing authorized Azure Outlook and GitHub connections, reconciles retained messages in the configured newsletter folder, and publishes through an explicit, verified GitHub Pages deployment. Prof. Kornhauser continues sending to `smartdrivingcars@princeton.edu` with no extra publishing step.

**Setting up on a new or wiped machine?** Follow [Restoring on a new machine](docs/newsletter-publishing.md#restoring-on-a-new-machine): install the tools, sign in, clone, and check access. Nothing has to be copied from the old computer.

**Administrator setup is required before enabling the scheduled reconciler.** Follow the [improvement plan and setup runbook](docs/newsletter-publishing.md) for reproducible Bicep adoption, the SDC Testing folder probe and isolated preview, production cutover, recovery, and optional Healthchecks.io and Resend notifications. The normal connector setup needs no new app-only Graph grant. Configuration names and empty credential placeholders are in [`example.env`](example.env).

For local imports, create a per-project virtual environment, install `requirements-dev.lock`, and run the safe renderer:

```zsh
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements-dev.lock
.venv/bin/python scripts/publish_newsletter.py --eml import/ISSUE.eml --dry-run
.venv/bin/python scripts/publish_newsletter.py --eml import/ISSUE.eml
```

Review and commit only generated files in `_newsletters/` and `newsletter/`. Raw email inputs are ignored by Git. Existing curated issues are never overwritten automatically.

Run CI checks locally with `docker-compose run --build --rm tests` or `./pipeline/test.sh`. The Docker test service has no network access and runs lint, format, type checks, and verbose tests. All Python packages, Ruby gems, container images, and publishing actions are pinned.

Use `azure/connector/deploy.zsh --dry-run` to inspect the existing-resource deployment. Test mode never commits newsletter content or publishes Pages. The original Azure arrival-trigger path is retained as an opt-in fallback. Its trigger-array bug is fixed in the template, and its GitHub receiver now validates payloads and deploys explicitly. See the runbook before enabling `NEWSLETTER_LEGACY_ENABLED`.

### Backfilling Old Newsletters

To bulk-import past newsletters from the Listserv archive using GETPOST wrapper emails:

```bash
# 1. Place Listserv GETPOST .eml files in backfill/
mkdir -p backfill/
# copy .eml files into backfill/

# 2. Preview what would be imported (no files written)
make backfill-dry-run

# 3. Run the import (skips duplicates automatically)
make backfill

# 4. Or use the script directly with options
python scripts/backfill_newsletters.py --dir backfill/ --limit 10 --verbose
```

The script extracts nested `message/rfc822` attachments from wrapper emails and feeds them through the existing `import_newsletter.py` pipeline. Deduplication checks `_newsletters/<slug>/index.md` before processing.

### Configuration

Newsletter processing can be configured via environment variables or `config/newsletter_config.yml`. See `SHARED_TASK_NOTES.md` for details.

## Citing the SmartDrivingCars Newsletter

### The site as a whole

To cite the site and its newsletter archive as a whole, credit both authors. GitHub shows this citation under **Cite this repository**, from [`CITATION.cff`](CITATION.cff).

> Alain Kornhauser and Michael Bino. *SmartDrivingCars Newsletter*. Princeton University, 2013–present. <https://smartdrivingcar.com/newsletter/>

For LaTeX, add this BibTeX entry to your `.bib` file.

```bibtex
@misc{smartdrivingcars,
  author       = {Kornhauser, Alain and Bino, Michael},
  title        = {{SmartDrivingCars} Newsletter},
  year         = {2026},
  howpublished = {Princeton University, \url{https://smartdrivingcar.com/newsletter/}},
  note         = {Published since 2013}
}
```

If your template does not provide `\url`, load it with `\usepackage{url}`. Then cite the site with `\cite{smartdrivingcars}`. Set `year` to the year you read it.

### The newsletter and single issues

Prof. Kornhauser writes the newsletter, so a citation of its content names only him. The [newsletter archive](https://smartdrivingcar.com/newsletter/) shows this citation under **Cite this newsletter**. It is the entry above with `author = {Kornhauser, Alain}`, and its year updates with each site build.

To cite one issue, use the issue's title, date, and page address. For example:

```bibtex
@misc{smartdrivingcars-10-01,
  author       = {Kornhauser, Alain},
  title        = {10.01 - Happy 2022},
  year         = {2022},
  month        = jan,
  howpublished = {{SmartDrivingCars} Newsletter, Princeton University, \url{https://smartdrivingcar.com/10.01-Happy_2022-010822/}},
  note         = {Issue dated January 9, 2022}
}
```

Keep `CITATION.cff`, `_includes/newsletter-citation.html` and this section in step. `tests/test_newsletter_citation.py` checks that they match.

## Modes & Makefile

Three run/build modes:

| Mode | Purpose | Config Files | Base URL | Docker Command |
|------|---------|--------------|----------|----------------|
| Local | Develop at `http://localhost:4040/` | `_config.yml,_config_local.yml` | (empty) | `make docker-local` |
| Preview | Simulate project site path | `_config.yml,_config_preview.yml` | `/smartdrivingcar` | `make docker-preview` |
| Production | Custom domain (smartdrivingcar.com) | `_config.yml,_config_prod.yml` | (empty) | `make docker-prod` |

Build only:
```bash
make build-preview
make build-prod
```

For native builds, install Ruby 3.3.10, install Bundler 4.0.23 with
`gem install bundler -v 4.0.23`, and run `bundle install` first. Run
`bundle exec ruby tests/test_email_edition.rb` for the email edition renderer
tests. The Make and Docker targets use `./scripts/jekyll` to load the renderer
for both previews and production builds.
