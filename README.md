# geng-language.github.io

Source for the Geng website, built with [Zola](https://www.getzola.org/).

Published at **https://geng-lang.org** by `.github/workflows/deploy.yml` on
every push to `main` (the repository's Pages source is "GitHub Actions"; its
custom domain is set in Settings → Pages, so there is no `CNAME` file).
`www.geng-lang.org` and `geng-language.github.io` redirect to it, and
`geng-language.org` is forwarded to it by its registrar.

## Local development

Zola is provided by [Devbox](https://www.jetify.com/devbox) (pinned in `devbox.json` to the same version CI uses):

```sh
devbox run serve    # http://127.0.0.1:1111 with live reload
devbox run serve-lan  # same, but reachable from other hosts at http://<this-host-ip>:1111
devbox run build    # output in public/
devbox run check    # build and check links
```

Or run `devbox shell` and use `zola` directly. When upgrading Zola, update both
`devbox.json` and `ZOLA_VERSION` in `.github/workflows/deploy.yml`.

## Layout

| Path | Purpose |
|---|---|
| `content/docs/` | Guides and tutorials |
| `content/reference/` | Language reference |
| `templates/` | Tera templates |
| `sass/site.scss` | Site styles |
| `syntaxes/geng.tmLanguage.json` | TextMate grammar for ` ```geng ` code blocks: a copy of geng-lang's `tools/textmate/geng.tmLanguage.json`, made by `./sync-grammar.sh` (change it there; `--check` says whether the copy is current) |

Pages in `docs/` and `reference/` are ordered by the `weight` front-matter field.

## Deployment

Pushes to `main` are built and deployed by `.github/workflows/deploy.yml`.
In the repo settings, set **Pages → Source** to **GitHub Actions**.

For a custom domain, set it under **Pages → Custom domain**. The workflow picks
up the resulting base URL automatically.
