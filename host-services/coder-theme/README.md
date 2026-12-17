# coder-theme

Gives the Coder dashboard and Coder Agents the Iris Glass Night look from
Omni-App and the Nunito font, and stops the iPhone PWA from zooming into the
chat box. Coder itself is unmodified. Traefik rewrites each Coder page load to
link `theme.css`, and this nginx image serves that file and the font from
`coder.tapiavala.com/coder-theme/`. See `docker-compose.snippet.yml` for the
routers and why they only match page loads.

## Editing the theme

`site/theme.css` overrides Coder's colour variables, such as
`--surface-primary`, inside `html.dark`. Coder reads each one as
`hsl(var(--name))`, so a value can carry an alpha channel, for example
`0 0% 100% / 0.07`. The colours apply to Coder's dark theme only, and the font
applies to both themes. A merge to `main` builds the image, Watchtower pulls it,
and the next page reload shows the change.

To try a change before merging, inject the CSS into a logged-in page as an
inline `<style>` with the fonts as `data:` URLs. Coder's
Content-Security-Policy allows both.

## Maintenance

A Coder update can rename a colour variable or a class that `theme.css`
targets, such as the chat input's `.relative.z-10.rounded-2xl.bg-surface-secondary`.
The affected parts then fall back to Coder's own look. If Traefik cannot
download the rewrite plugin at startup, it drops the `coder-pages` router and
serves stock Coder pages.

The font is Nunito from `@fontsource-variable/nunito`, under the SIL Open Font
License (`site/fonts/OFL.txt`).
