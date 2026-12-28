# portfolio

The portfolio of Francis Wilfred Antiporda, live at
<https://wilfred-website.vercel.app>.

Plain HTML, CSS and JavaScript. There is no build step, no framework and
nothing to install. What is in this folder is what the browser gets.

## Running it

```bash
cd portfolio
python3 -m http.server 8090   # then open http://localhost:8090
```

Vercel serves clean addresses (`/resume`), a plain server does not
(`/resume.html`). The links between pages work on both.

## The idea

Four projects have a real client, and all four are within ten kilometres of
each other in northern Cavite. So the home page is a map. It is coloured like a
nautical chart: white deep water, pale blue shallows, buff land. On a printed
chart, magenta marks what a sailor has to notice. Here it marks everything a
visitor can act on, and nothing else.

Each client gets a stop on the map and one small thing to try, taken from the
real rule in the real project: raise the river, try to skip a lesson, take a
payment, look at a booking as a guest and as staff.

## Layout

```
portfolio/
├── index.html            home: the map and its four stops, six more projects,
│                         skills, experience, certificates, contact
├── resume.html           the résumé as a page, and the source of the PDF
├── 404.html              guesses which page a mistyped address was after
├── projects/             eight case studies
├── css/style.css         every style, with a table of contents at the top
├── js/
│   ├── boot.js           runs before the first paint: theme, name intro
│   ├── site.js           every page: search, menu, theme, image viewer, intro
│   ├── home.js           the map, the four stops, the reflex court
│   ├── fit.js            compares a pasted job post with the projects
│   ├── calc.js           AutoCare's money function, on its case study
│   ├── gears.js          the gear demo on the Bike Guide case study
│   └── notfound.js       the guess on the 404 page
├── assets/map/           northern Cavite as one SVG
├── assets/fonts/         Overpass, and its licence
├── assets/img/           pictures; certificates in certs/, coding camp in pcc/
├── tools/                two scripts to run by hand, see below
└── vercel.json           clean addresses, security headers, caching
```

The Fraunces and IBM Plex fonts, the `shot-*.webp` pictures, `avatar.jpg` and
`floodguard/dashboard.webp` are left over from earlier designs. The Ysabeau
font, `ac-home.webp` and `ac-services.webp` (AutoCare with sample data) are
left over from drafts of this one. No page loads any of them. With the fonts'
licences that is 30 files.

## Rules this site keeps

- **Every claim can be checked.** A number on the site was measured by running
  that project's own tests, not copied from its README. Say "not in use yet"
  when it is not in use yet. Re-measure before changing a number:

  ```bash
  (cd autocare && npm test && npm run test:db)
  (cd rallyready && npm test)
  (cd hiroshi-grill && npm test && npm run db:test)
  (cd firestore-tests && npm test)     # Corruption Watch's share is 25
  ```

- **People and events come from the record.** What a client said, who was in a
  room, what came first: write it only if Francis has said it or a project's own
  files show it. A photograph proves what is in the picture and nothing more.
- **Skills are evidence, not ratings.** A skill is on the page only if a
  project's own code uses it. It is written down in two places that have to
  agree: the table in `index.html` and the `SKILLS` list in `js/fit.js`. Change
  both.
- **No inline `<script>`, `<style>` or `style="..."`.** The content security
  policy in `vercel.json` blocks all three in production, and it does so
  silently. Set a custom property from a script with
  `el.style.setProperty(...)`, which it allows.
- **It has to work without JavaScript.** All the text is in the HTML. Anything
  that needs a script to do something is hidden when there is none: the things
  to try, and any sentence that points at them (`class="js-only"`).
- **Reduced motion turns every animation off**, and each scene then shows its
  finished state.
- **Every text and background pair is WCAG AA**, in both themes, the map
  labels included. Colours are custom properties at the top of `style.css`.
  The dark theme appears there twice, once for the system setting and once for
  the button, so change both.
- **No em dashes or en dashes.** Use a full stop, a comma or a colon. From the
  repository root this should print nothing:

  ```bash
  LC_ALL=C grep -rnIP '\xE2\x80[\x93\x94]' portfolio
  ```

## How the main parts work

**The map.** `assets/map/cavite.svg` holds only shapes, one `<path>` per layer
(land, towns, roads, rivers, depth lines), and pages draw them with `<use>` so
the stylesheet can colour them for either theme. They were traced from
OpenStreetMap data, by way of OpenFreeMap's vector tiles, projected flat and
simplified. The licence asks for credit, which is in the footer of every page
that shows the map. Keep it there.

`js/home.js` moves the map. `VIEWS` lists the point to centre on for each stop
and how much ground has to stay visible. The camera is one CSS transform on the
SVG. The labels are HTML on top of it, moved separately so they stay readable
at any zoom, with the same duration and easing so they never drift from the
ground. On a phone the map sits still under the headline instead.

**The four stops.** The rules behind them live in `js/home.js`. The river
levels and the Filipino wording are the ones on Noveleta's public page, and the
levels themselves were set by its disaster office. If a project changes its
rule, change it here.

**The job post check.** `js/fit.js` looks for whole words from its list and
sorts them into three answers: shown in a project, related, or not here yet.
The honest third answer is the point of it. Order matters: each match is
blanked out before the next skill looks, so "React Native" is taken before
"React" can claim it. Words that are ordinary English on their own ("react to",
"express interest") are left out on purpose. Nothing typed is stored or sent.

**The calculator.** `js/calc.js` is a copy of `autocare/lib/calc.ts`, because a
page without a build step cannot import TypeScript. The original is the source
of truth. After either file changes:

```bash
node portfolio/tools/compare-calc.mjs   # 2,000 jobs through both, 0 different
```

**The name intro.** Plays once per visit, on the home page only, for about two
seconds. `boot.js` decides before the first paint so the page never flashes up
and gets covered. Any click, key or scroll skips it. It never plays with
reduced motion or on a link to a section.

**The titles that travel.** Clicking a project carries its name from one page
to the next, using the browser's own view transitions. The two ends share a
`view-transition-name`, listed near the end of section 13 in `style.css`.
Browsers without the feature just open the page.

**Search.** Ctrl K, `/`, or the button. The list is `INDEX` in `js/site.js`. A
new page or project has to be added there by hand, and in `sitemap.xml` and
`js/notfound.js`.

**Print.** Section 14 of `style.css`. On paper the things to try are left out,
links show their address, and the skills table prints project names instead of
dots.

## The résumé PDF

`assets/francis-wilfred-antiporda-cv.pdf` is printed from `resume.html`, never
edited, so the two cannot say different things. After changing the page:

```bash
python3 portfolio/tools/make-resume-pdf.py
```

It stops with an error if the result is not two pages. Look at both before
publishing. It needs Playwright and fonttools; without them, open `/resume` and
use Print, then Save as PDF.

On the résumé, Certicode is the role and the stack only. No client or project
names from there belong on this site.

## Pictures

- **People.** The coding camp photographs were taken by the LPU Cavite CCS
  Student Government, and the credit stays with them. In the FloodGuard photos
  every readable ID card is blurred, and the bench photo is cropped because a
  phone number was on the laptop screen. The whole team agreed to the
  presentation photos being public. Do not swap in the originals.
- **Flare has no screenshots.** It is an internal system of the Bureau of Fire
  Protection in Imus and its repository is private for that reason. The case
  study describes it and draws one rule as a sketch. Do not copy screens,
  photographs or documents from it into this public repository.
- **Certificates are the issuer's own documents.** Each has a full version and
  a small `-sm` one for the page. Never redraw a certificate or a badge that
  has not been supplied.
- **App screens are real**, taken from the running apps with made-up customers.
- **Files keep their name for a day.** `/assets/` is cached for 24 hours, so a
  replaced picture can take that long to reach someone who has visited before.
  Never add `immutable`: it needs a hash in the file name, and nothing here
  adds one.
- `og.jpg` (1200 by 630) is what LinkedIn and Messenger show. It is JPEG
  because some of them still refuse WebP. It is a picture of the home page, so
  retake it when the headline changes. `avatar-sm.jpg` is the icon for a phone's
  home screen.

## Checks

`.github/workflows/static-sites-ci.yml` runs two on every push: one parses all
the JavaScript, one follows every internal link and `#anchor`. To run them
here, from the repository root:

```bash
node --experimental-vm-modules .github/scripts/check-static-js.mjs portfolio
node .github/scripts/check-links.mjs portfolio
```

Neither looks at behaviour or at outside links. Before publishing a visual
change, look at it in both themes, at a phone's width, with the keyboard only,
and with JavaScript off.

Two outside links depend on this repository's name, because GitHub Pages serves
them: CycleMind AI at `wilfredds.github.io/My_Projects/` and Bike Guide PH
under it. Renaming the repository breaks both.

## Deploying

Vercel builds this folder on every push. **Root Directory** is `portfolio`,
the framework preset is **Other**, and there is no build command.

`ignoreCommand` in `vercel.json` skips the build when a push did not touch this
folder, since the repository holds other projects too. Exit code 0 means skip.
It cannot help on a branch with no `portfolio/` folder, such as `gh-pages`:
Vercel looks for the folder first and fails there. Silencing those takes the
same command under Settings, Git, Ignored Build Step in the dashboard.

### Moving to your own domain

**1. This repository.** The address is written out in full in 13 files, because
crawlers and link previews need it that way. From the repository root, with the
new one in place of `example.com`:

```sh
grep -rlI --exclude=README.md 'wilfred-website\.vercel\.app' portfolio \
  | xargs sed -i 's#wilfred-website\.vercel\.app#example.com#g'
grep -rnI --exclude=README.md 'wilfred-website\.vercel\.app' portfolio   # must print nothing
```

Keep the `-I`. It skips binary files, and the résumé PDF is one: changing the
length of text inside a PDF breaks the index at its end. Make the PDF again
from the updated page instead. On macOS it is `sed -i ''`.

**2. Vercel.** Add the domain under Settings, Domains, and create the DNS
records it asks for. Then make `wilfred-website.vercel.app` redirect to it with
**308**, which tells search engines the move is permanent. The project's first
address, `my-projects-kappa-two.vercel.app`, redirects with 307 today; point it
straight at the new domain, also with 308.

**3. After it is live.** Submit `/sitemap.xml` in Google Search Console, and
paste the address into LinkedIn's Post Inspector so it fetches the new preview.
`Strict-Transport-Security` covers subdomains, so for two years every subdomain
has to serve HTTPS. Do not submit the domain to hstspreload.org casually;
coming off that list takes months.
