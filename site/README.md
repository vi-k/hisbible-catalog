# The HisBible website

Pages about the HisBible app: <https://hisbible.yet-another.dev>. Built with
Astro into plain HTML without scripts; GitHub Pages serves it from `main`
(`.github/workflows/site.yml`).

## Commands

Run them in this folder, with Node no older than `package.json` asks for:

- `npm ci` installs the packages;
- `npm run dev` shows the site and follows your edits;
- `npm run build && npm test` builds into `dist/` and checks the result;
- `npm run preview` shows what was built.

## Where things are

| path | what it holds |
|---|---|
| `site.json` | the address and `base`; every link is built from them |
| `src/lib/site.mjs` | languages and pages: the menu, language pairs and sitemap read them here |
| `src/content/home/` | the texts of the home page |
| `src/content/pages/` | topic pages; `title`, `description` and screenshots are in the front matter; `under` is the section a screenshot belongs to: on a narrow screen it stands at the end of that section |
| `src/content/releases/` | “What's new”, one file per version |
| `src/data/app.json` | the App Store version and the platforms: a new platform is a new entry with the store's name and, if there is one, its badge |
| `src/data/strings.json` | labels of the menu, buttons and service pages |
| `src/assets/shots/` | app screenshots, WebP, 900 px wide |
| `sample/` | the interlinear sample |
| `og/` | the picture for social networks and the site icons: `og/render.sh` |

The privacy policy and the support page are `PRIVACY*.md` and `SUPPORT*.md` in
the root of the repository. The stores and the app itself link to those files,
so edit them there; the site reads the same files.

In the texts, `page:install` links to a page in the same language, and
`{translations}` and `{languages}` are numbers from the catalog. The build
counts them from `index/index.json`: translations are rounded down to a hundred
(“over 1,300”), languages to the nearest one (“about 1,000”). Don't type the
numbers in by hand; a test looks for that.

## A new version of the app

1. Set `version` in `src/data/app.json` once the version is out in the App
   Store.
2. Add `src/content/releases/{en,ru}/<version>.md`.
3. Update the screenshots and texts if the screens have changed.

## The interlinear sample

`sample/words.json` holds John 1:1–5 in the Greek text of the module `grcbyz`
and Genesis 1:1–3 in the Hebrew text of `hebwlc`, both in the public domain.
The word translations are our own.
For the screenshot, build modules from it at the root of the repository:

```sh
dart run site/sample/build_sample.dart <folder>
```

They do not go into the catalog.

## Screenshots

Only free texts may appear in them: the Synodal translation, Andrey Desnitsky's
translation, WEB, OEB, public domain commentaries and our own interlinear
sample. KJV won't do: in the United Kingdom the Crown holds the rights to it.
Take them on a 6.9″ iPhone with the phone set to Russian and to English, in the
light theme; `dark` is the dark one. Shrink a screenshot before adding it:

```sh
cwebp -q 88 -resize 900 0 <screenshot>.png -o src/assets/shots/<language>/<name>.webp
```

## Publishing

`site.yml` builds and checks the site on every change to `site/`, `PRIVACY*.md`
or `SUPPORT*.md`, and publishes it from `main`. It also runs after each catalog
build, since the numbers may have changed. It always builds the tip of `main`,
even when an old run is repeated; otherwise an old privacy policy could come
back. If only the deployment failed, `fresh.sh` lets it repeat just while the
sources on `main` are the same; otherwise re-run all jobs. To roll back, `git revert` the change to the site.

`main` is shared with the catalog, so pushing the site also pushes any catalog
commits that have not been pushed yet. Look at `git log origin/main..<commit>`
first, and then push exactly that commit: `git push origin <commit>:main`.

Put the ownership files from Google and Yandex into `public/` as they are.
