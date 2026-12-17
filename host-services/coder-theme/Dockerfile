FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY site/ /usr/share/nginx/html/coder-theme/
# One stylesheet with the switcher styles and every theme, each scoped to
# html[data-coder-theme="<id>"], so switching themes needs no extra download.
RUN cd /usr/share/nginx/html/coder-theme && cat base.css themes/*.css > theme.css
