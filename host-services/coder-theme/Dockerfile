FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY site/ /usr/share/nginx/html/coder-theme/
# One stylesheet with the switcher styles, every theme (each scoped to
# html[data-coder-theme="<id>"]) and every font's @font-face rules, so switching
# needs no extra stylesheet. Browsers download a font file only once it is used.
RUN cd /usr/share/nginx/html/coder-theme && cat base.css themes/*.css fonts/*.css > theme.css
