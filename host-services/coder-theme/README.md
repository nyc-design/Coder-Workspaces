# coder-theme

Adds switchable themes to the Coder dashboard and Coder Agents, and stops the
iPhone PWA from zooming into the chat box. Coder itself is unmodified. Traefik
rewrites each Coder page load to add `theme.css` and `theme.js`, and this nginx
image serves them and the fonts from `coder.tapiavala.com/coder-theme/`. See
`docker-compose.snippet.yml` for the routers and why they only match page loads.

`theme.js` applies the theme saved in the browser's `localStorage` before Coder
renders, then adds a floating menu button. Drag the button anywhere, and tap
it to fan out a ring of five circles: Themes, Fonts, Motion, and links to
Coder's workspaces list (`/workspaces`) and Agents page (`/agents`). Tapping
Themes, Fonts or Motion puts that circle's icon on the centre button and swaps
the ring for a ring of its options, led by a back circle. Each font option shows "Aa" in that
font. Tapping the centre button or pressing Escape goes back one level. Each
ring faces the middle of the screen and only uses the part that is on screen,
and when the inner ring is full the next circles go on a ring further out. The
choices and the button position are saved per browser.

Motion picks the moving background behind the glass themes, in each theme's
own colours (`MOTIONS` in `theme.js`, animations in `base.css`). Glows, the
default, sends three soft glows across the screen. Glass bubbles, Bokeh and
Colour shift are adapted from the CodePens
[Glassmorphism Animated](https://codepen.io/jspilka95/pen/vYXXWOE),
[Bokeh effect (CSS)](https://codepen.io/Mamboleoo/pen/BxMQYQ) and
[4 pixel gradient](https://codepen.io/desandro/pen/BzJZQv). Still turns the
motion off. Every motion stays still when the device asks for reduced motion. A sub-menu keeps its options on one ring, made larger if
needed, and only uses a second ring when one ring cannot fit on screen. The default
theme is Iris Glass Night, the look from Omni-App. Citrus Glass Night is the
same look in mint, lemon and pale aqua. Mist Glass Day is a light theme of
frosted white glass over a steel-blue sky, and Circuit Glass Night is charcoal
glass on a black dot grid with neon green. Plus Glass Night puts Iris Glass
Night's white glass panes on the same black, under a sparser grid of thin plus
signs, with aqua #03fcbe. Circuit Duo Night is Circuit Glass Night with blue
#039dfc and red #fc0339 instead of green. "Coder default" restores Coder's own
colours. The default font is Nunito, and "Geist" is Coder's own.

## Adding or editing a theme

1. Add `site/themes/<id>.css` with every rule scoped to
   `html[data-coder-theme="<id>"]`. See `iris-glass-night.css` for an example.
2. Add an entry with the same `id`, a `name` and swatch `colors` to `THEMES`
   in `site/theme.js`. `test.sh` fails when the two do not match. Set `mode`
   to `"light"` or `"dark"` to keep Coder in that mode while the theme is on,
   whatever the user's Coder appearance setting is. For example, Mist Glass
   Day sets `mode: "light"` so it works for a user whose Coder is dark.

## Adding a font

1. Copy the variable woff2 files from `@fontsource-variable/<id>` into
   `site/fonts/`, and add the font's copyright line to `site/fonts/OFL.txt`.
2. Add `site/fonts/<id>.css` with the `@font-face` rules. See `nunito.css`.
3. Add an entry with the same `id`, a `name` and the CSS `family` to `FONTS`
   in `site/theme.js`.

The image build concatenates `site/base.css`, every theme and every font into one
`theme.css`, so switching themes is instant. A theme overrides Coder's colour
variables, such as `--surface-primary`, usually inside `.dark`. Coder reads each
variable as `hsl(var(--name))`, so a value can carry an alpha channel, for
example `0 0% 100% / 0.07`. A merge to `main` builds the image, Watchtower pulls
it, and the next page reload shows the change.

To try a change before merging, inject the CSS into a logged-in page as an
inline `<style>` with the fonts as `data:` URLs, which Coder's
Content-Security-Policy allows. Inline scripts are blocked, so run `theme.js`
through the browser's developer tools or Playwright's `page.evaluate`.

## Maintenance

A Coder update can rename a colour variable or a class that `theme.css`
targets, such as the chat input's `.relative.z-10.rounded-2xl.bg-surface-secondary`.
The affected parts then fall back to Coder's own look. If Traefik cannot
download the rewrite plugin at startup, it drops the `coder-pages` router and
serves stock Coder pages.

The Nunito, Quicksand and Lexend fonts come from `@fontsource-variable`, under
the SIL Open Font License (`site/fonts/OFL.txt`).
