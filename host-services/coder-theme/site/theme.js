/*
 * Coder theme switcher. Traefik adds this script to the <head> of every Coder
 * page, so the saved theme is applied before Coder renders and never flashes.
 * It then adds a floating button that can be dragged anywhere and opens a ring
 * of theme swatches, in the style of Hadar Weiss's "Pure CSS Circle Menu".
 * The last circle in the ring, "Aa", swaps the ring for a list of fonts.
 *
 * To add a theme, add site/themes/<id>.css with every rule scoped to
 * html[data-coder-theme="<id>"], then add an entry to THEMES below.
 * To add a font, add its woff2 files and site/fonts/<id>.css with the
 * @font-face rules, then add an entry to FONTS below.
 */
(() => {
  const THEME_KEY = "coder-theme";
  const POSITION_KEY = "coder-theme-button-position";
  const DEFAULT_THEME = "iris-glass-night";
  const FONT_KEY = "coder-font";
  const DEFAULT_FONT = "nunito";
  // colors draws the swatch: a conic gradient of the theme's main colours.
  // mode is the Coder colour mode the theme is drawn for ("light" or "dark").
  // theme.js keeps Coder in that mode while the theme is on, whatever Coder's
  // own appearance setting is. A theme without mode follows Coder's setting.
  const THEMES = [
    { id: "coder", name: "Coder default", colors: ["#09090b", "#3f3f46", "#a1a1aa", "#09090b"] },
    { id: "iris-glass-night", name: "Iris Glass Night", mode: "dark", colors: ["#5b2bb5", "#2a2f8f", "#0e7c74", "#2dd4bf", "#5b2bb5"] },
    { id: "citrus-glass-night", name: "Citrus Glass Night", mode: "dark", colors: ["#00ffbb", "#b6e5e7", "#fbff25", "#00ffbb"] },
    { id: "mist-glass-day", name: "Mist Glass Day", mode: "light", colors: ["#7fa3b8", "#5f74a8", "#eef0f4", "#7fa3b8"] },
    { id: "circuit-glass-night", name: "Circuit Glass Night", mode: "dark", colors: ["#050605", "#1d3d22", "#3ddc55", "#050605"] },
  ];
  // family is the CSS font-family for Coder's text and for the font's "Aa" circle.
  // Monospace (code, terminals, diffs) always keeps Coder's fonts.
  const FONTS = [
    { id: "geist", name: "Geist (Coder default)", family: '"Geist Variable", system-ui, sans-serif' },
    { id: "system", name: "System (SF Pro on Apple)", family: "-apple-system, BlinkMacSystemFont, system-ui, sans-serif" },
    { id: "nunito", name: "Nunito", family: '"Nunito Variable", system-ui, sans-serif' },
    { id: "quicksand", name: "Quicksand", family: '"Quicksand Variable", system-ui, sans-serif' },
    { id: "lexend", name: "Lexend", family: '"Lexend Variable", system-ui, sans-serif' },
  ];

  const BUTTON_SIZE = 44;
  // The inner ring's radius, the distance between rings, and the distance
  // between neighbouring circles on a ring, all in pixels.
  const RING_RADIUS = 64;
  const RING_GAP = 52;
  const CIRCLE_SPACING = 50;
  const MAX_RINGS = 4;
  // A ring never spreads wider than this, so it still fans out from the button.
  const MAX_ARC_DEGREES = 200;
  const ARC_SAMPLE_DEGREES = 3;
  const SWATCH_SIZE = 40;
  const FONT_PANEL_GAP = 10;
  const EDGE_GAP = 8;
  // A press that moves further than this many pixels is a drag, not a tap.
  const DRAG_THRESHOLD = 6;

  const PALETTE_ICON =
    '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
    '<path d="M12 3a9 9 0 1 0 0 18c1.1 0 1.7-.8 1.7-1.7 0-.5-.2-.9-.5-1.2-.3-.3-.5-.7-.5-1.2 0-.9.8-1.7 1.7-1.7H16a5 5 0 0 0 5-5c0-4-4-7.2-9-7.2Z"/>' +
    '<circle cx="7.5" cy="11" r="1.2" fill="currentColor"/><circle cx="10" cy="7" r="1.2" fill="currentColor"/>' +
    '<circle cx="14.5" cy="7" r="1.2" fill="currentColor"/><circle cx="17" cy="11" r="1.2" fill="currentColor"/></svg>';

  /** Returns the stored value for key, or null when storage is unavailable. */
  function readStorage(key) {
    try {
      return localStorage.getItem(key);
    } catch {
      return null;
    }
  }

  /** Stores value under key, and does nothing when storage is unavailable. */
  function writeStorage(key, value) {
    try {
      localStorage.setItem(key, value);
    } catch {}
  }

  /** Returns the saved theme id, or DEFAULT_THEME when none is saved or it no longer exists. */
  function savedThemeId() {
    const themeId = readStorage(THEME_KEY);
    return THEMES.some((theme) => theme.id === themeId) ? themeId : DEFAULT_THEME;
  }

  /** Switches the page to themeId by setting the attribute that the theme CSS is scoped to. */
  function applyTheme(themeId) {
    document.documentElement.dataset.coderTheme = themeId;
    applyMode();
  }

  // The mode Coder itself last set on <html>, restored when a theme without a
  // mode is chosen. Coder writes "light" or "dark" as the class of <html>.
  // writtenMode is the mode this script last wrote, so the observer below can
  // tell Coder's writes from its own.
  let coderMode = null;
  let writtenMode = null;

  /** Returns the mode class ("light" or "dark") currently on <html>, or null when there is none. */
  function currentModeClass() {
    const { classList } = document.documentElement;
    return classList.contains("dark") ? "dark" : classList.contains("light") ? "light" : null;
  }

  /** Puts <html> in the current theme's mode, or back in Coder's own mode when the theme has none. */
  function applyMode() {
    const root = document.documentElement;
    const theme = THEMES.find((entry) => entry.id === root.dataset.coderTheme);
    const systemMode = window.matchMedia?.("(prefers-color-scheme: light)").matches ? "light" : "dark";
    const wanted = theme?.mode ?? coderMode ?? systemMode;
    if (currentModeClass() === wanted) return;
    // Before Coder has rendered there is no mode class, and nothing to correct yet.
    if (!currentModeClass() && !theme?.mode) return;
    writtenMode = wanted;
    root.classList.remove("light", "dark");
    root.classList.add(wanted);
    root.style.colorScheme = wanted;
  }

  // Coder sets the class whenever it renders the theme. Record what it set,
  // then put the theme's mode back. applyMode changes nothing once the class
  // already matches, so this does not loop.
  new MutationObserver(() => {
    const mode = currentModeClass();
    if (mode && mode !== writtenMode) coderMode = mode;
    applyMode();
  }).observe(document.documentElement, { attributes: true, attributeFilter: ["class"] });

  /** Returns the saved font, or the DEFAULT_FONT entry when none is saved or it no longer exists. */
  function savedFont() {
    const fontId = readStorage(FONT_KEY);
    return FONTS.find((font) => font.id === fontId) ?? FONTS.find((font) => font.id === DEFAULT_FONT);
  }

  /** Switches Coder's text to font.family through the variable that base.css reads. */
  function applyFont(font) {
    document.documentElement.dataset.coderFont = font.id;
    document.documentElement.style.setProperty("--coder-font-family", font.family);
  }

  applyTheme(savedThemeId());
  applyFont(savedFont());

  /** Adds the floating button and its swatches to the page, once. */
  function buildSwitcher() {
    if (document.getElementById("coder-theme-switcher")) return;

    const switcher = document.createElement("div");
    switcher.id = "coder-theme-switcher";

    const toggle = document.createElement("button");
    toggle.type = "button";
    toggle.className = "coder-theme-toggle";
    toggle.title = "Theme";
    toggle.setAttribute("aria-label", "Choose a theme");
    toggle.setAttribute("aria-expanded", "false");
    toggle.innerHTML = PALETTE_ICON;

    const swatches = THEMES.map((theme) => {
      const swatch = document.createElement("button");
      swatch.type = "button";
      swatch.className = "coder-theme-swatch coder-theme-ring";
      swatch.title = theme.name;
      swatch.tabIndex = -1;
      swatch.setAttribute("aria-label", theme.name);
      swatch.style.background = `conic-gradient(${theme.colors.join(", ")})`;
      swatch.addEventListener("click", () => {
        writeStorage(THEME_KEY, theme.id);
        applyTheme(theme.id);
        markSelectedSwatch();
      });
      return swatch;
    });

    const fontNode = document.createElement("button");
    fontNode.type = "button";
    fontNode.className = "coder-theme-swatch coder-theme-ring coder-theme-font-node";
    fontNode.title = "Font";
    fontNode.tabIndex = -1;
    fontNode.setAttribute("aria-label", "Choose a font");
    fontNode.setAttribute("aria-expanded", "false");
    fontNode.textContent = "Aa";
    fontNode.addEventListener("click", () => setFontsOpen(true));

    const fontPanel = document.createElement("div");
    fontPanel.className = "coder-theme-font-panel";
    fontPanel.setAttribute("aria-label", "Fonts");
    const fontHeading = document.createElement("div");
    fontHeading.className = "coder-theme-font-heading";
    fontHeading.textContent = "Font";
    // Each option shows its name in its own font, so the list doubles as a preview.
    const fontOptions = FONTS.map((font) => {
      const option = document.createElement("button");
      option.type = "button";
      option.className = "coder-theme-font-option";
      option.tabIndex = -1;
      option.textContent = font.name;
      option.style.fontFamily = font.family;
      option.addEventListener("click", () => {
        writeStorage(FONT_KEY, font.id);
        applyFont(font);
        markSelectedSwatch();
      });
      return option;
    });
    fontPanel.append(fontHeading, ...fontOptions);

    // "Aa" comes first, so it is always on the inner ring next to the button.
    const ringItems = [fontNode, ...swatches];
    switcher.append(...ringItems, fontPanel, toggle);
    document.body.append(switcher);

    /** Sets aria-pressed on the swatch of the current theme and the option of the current font only. */
    function markSelectedSwatch() {
      const { coderTheme, coderFont } = document.documentElement.dataset;
      swatches.forEach((swatch, index) => {
        swatch.setAttribute("aria-pressed", String(THEMES[index].id === coderTheme));
      });
      fontOptions.forEach((option, index) => {
        option.setAttribute("aria-pressed", String(FONTS[index].id === coderFont));
      });
    }



    /** Moves the button so its top-left corner is at left and top, kept inside the viewport. */
    function placeButton(left, top) {
      const maxLeft = window.innerWidth - BUTTON_SIZE - EDGE_GAP;
      const maxTop = window.innerHeight - BUTTON_SIZE - EDGE_GAP;
      switcher.style.left = `${Math.min(Math.max(left, EDGE_GAP), maxLeft)}px`;
      switcher.style.top = `${Math.min(Math.max(top, EDGE_GAP), maxTop)}px`;
    }

    /** Places the button at its saved position, stored as fractions of the viewport so it survives rotation. */
    function restorePosition() {
      let saved = null;
      try {
        saved = JSON.parse(readStorage(POSITION_KEY));
      } catch {}
      // The default is the right edge, a third of the way down, clear of the chat box and send button.
      const fractionX = saved?.x ?? 1;
      const fractionY = saved?.y ?? 0.33;
      placeButton(fractionX * window.innerWidth, fractionY * window.innerHeight);
    }

    /** Saves the button's current position as fractions of the viewport. */
    function savePosition() {
      const rect = switcher.getBoundingClientRect();
      writeStorage(POSITION_KEY, JSON.stringify({ x: rect.left / window.innerWidth, y: rect.top / window.innerHeight }));
    }

    /**
     * Places the circles on rings around the button. Each ring is an arc that
     * faces the middle of the screen and only covers the part of the ring that
     * is on screen. The inner ring is filled first, with the circles
     * CIRCLE_SPACING pixels apart, and the rest go to the next ring out. For
     * example, with the button on the right edge, the inner ring holds four
     * circles and a seventh theme starts a second ring.
     */
    function layOutSwatches() {
      const rect = switcher.getBoundingClientRect();
      const centerX = rect.left + BUTTON_SIZE / 2;
      const centerY = rect.top + BUTTON_SIZE / 2;
      const towardCenter = Math.atan2(window.innerHeight / 2 - centerY, window.innerWidth / 2 - centerX);
      const half = SWATCH_SIZE / 2 + EDGE_GAP;
      const isOnScreen = (angle, radius) => {
        const x = centerX + Math.cos(angle) * radius;
        const y = centerY + Math.sin(angle) * radius;
        return x >= half && x <= window.innerWidth - half && y >= half && y <= window.innerHeight - half;
      };
      const step = (ARC_SAMPLE_DEGREES * Math.PI) / 180;
      const maxHalfArc = (MAX_ARC_DEGREES * Math.PI) / 360;

      /** Returns [start, end] angles of the on-screen part of the ring at radius around towardCenter, or null. */
      function visibleArc(radius) {
        // Walk out from the angle closest to towardCenter that is on screen.
        let middle = null;
        for (let offset = 0; offset <= Math.PI && middle === null; offset += step) {
          for (const angle of [towardCenter + offset, towardCenter - offset]) {
            if (isOnScreen(angle, radius)) {
              middle = angle;
              break;
            }
          }
        }
        if (middle === null) return null;
        let start = middle;
        let end = middle;
        while (end - middle < maxHalfArc && isOnScreen(end + step, radius)) end += step;
        while (middle - start < maxHalfArc && isOnScreen(start - step, radius)) start -= step;
        return [start, end];
      }

      let placed = 0;
      for (let ring = 0; placed < ringItems.length && ring < MAX_RINGS; ring++) {
        const radius = RING_RADIUS + ring * RING_GAP;
        const arc = visibleArc(radius);
        if (!arc) continue;
        const [start, end] = arc;
        const angleApart = CIRCLE_SPACING / radius;
        const capacity = Math.floor((end - start) / angleApart) + 1;
        // The last ring that is allowed takes everything left, even if crowded.
        const count = ring === MAX_RINGS - 1 ? ringItems.length - placed : Math.min(capacity, ringItems.length - placed);
        const spread = (count - 1) * angleApart;
        // Centre the circles on towardCenter, slid along the arc so none leave it.
        const middle = Math.min(Math.max(towardCenter, start + spread / 2), end - spread / 2);
        for (let index = 0; index < count; index++) {
          const angle = middle - spread / 2 + index * angleApart;
          const item = ringItems[placed + index];
          item.style.setProperty("--offset-x", `${Math.cos(angle) * radius}px`);
          item.style.setProperty("--offset-y", `${Math.sin(angle) * radius}px`);
        }
        placed += count;
      }
    }

    /**
     * Places the font list beside the button, on the side facing the middle of
     * the screen, and keeps it fully on screen.
     */
    function layOutFontPanel() {
      const rect = switcher.getBoundingClientRect();
      const width = fontPanel.offsetWidth;
      const height = fontPanel.offsetHeight;
      const opensRight = rect.left + BUTTON_SIZE / 2 < window.innerWidth / 2;
      const clamp = (value, min, max) => Math.min(Math.max(value, min), max);
      const left = clamp(opensRight ? rect.right + FONT_PANEL_GAP : rect.left - FONT_PANEL_GAP - width, EDGE_GAP, window.innerWidth - EDGE_GAP - width);
      const top = clamp(rect.top + BUTTON_SIZE / 2 - height / 2, EDGE_GAP, window.innerHeight - EDGE_GAP - height);
      fontPanel.style.left = `${left - rect.left}px`;
      fontPanel.style.top = `${top - rect.top}px`;
      fontPanel.style.transformOrigin = `${rect.left + BUTTON_SIZE / 2 - left}px ${rect.top + BUTTON_SIZE / 2 - top}px`;
    }

    /** Swaps the ring for the font list when open is true, and back otherwise. */
    function setFontsOpen(open) {
      if (open) layOutFontPanel();
      switcher.toggleAttribute("data-fonts-open", open);
      fontNode.setAttribute("aria-expanded", String(open));
      fontOptions.forEach((option) => {
        option.tabIndex = open ? 0 : -1;
      });
      ringItems.forEach((item) => {
        item.tabIndex = open || !switcher.hasAttribute("data-open") ? -1 : 0;
      });
      if (open) fontOptions.find((option) => option.getAttribute("aria-pressed") === "true")?.focus({ preventScroll: true });
    }

    /** Opens the ring when open is true and closes it otherwise. */
    function setOpen(open) {
      if (open) {
        layOutSwatches();
        markSelectedSwatch();
      } else {
        setFontsOpen(false);
      }
      switcher.toggleAttribute("data-open", open);
      toggle.setAttribute("aria-expanded", String(open));
      ringItems.forEach((item, index) => {
        item.tabIndex = open ? 0 : -1;
        // Stagger the pop-out, and close all circles together.
        item.style.transitionDelay = open ? `${index * 45}ms` : "0ms";
      });
    }

    let press = null;
    let suppressNextClick = false;

    toggle.addEventListener("pointerdown", (event) => {
      const rect = switcher.getBoundingClientRect();
      press = { startX: event.clientX, startY: event.clientY, offsetX: event.clientX - rect.left, offsetY: event.clientY - rect.top, dragging: false };
      toggle.setPointerCapture(event.pointerId);
    });

    toggle.addEventListener("pointermove", (event) => {
      if (!press) return;
      if (!press.dragging && Math.hypot(event.clientX - press.startX, event.clientY - press.startY) > DRAG_THRESHOLD) {
        press.dragging = true;
        setOpen(false);
        switcher.setAttribute("data-dragging", "");
      }
      if (press.dragging) placeButton(event.clientX - press.offsetX, event.clientY - press.offsetY);
    });

    const endPress = () => {
      if (press?.dragging) {
        suppressNextClick = true;
        switcher.removeAttribute("data-dragging");
        savePosition();
      }
      press = null;
    };
    toggle.addEventListener("pointerup", endPress);
    toggle.addEventListener("pointercancel", endPress);

    // A tap or the keyboard opens the ring. The click that ends a drag does not.
    toggle.addEventListener("click", () => {
      if (suppressNextClick) {
        suppressNextClick = false;
        return;
      }
      setOpen(!switcher.hasAttribute("data-open"));
    });

    document.addEventListener(
      "pointerdown",
      (event) => {
        if (switcher.hasAttribute("data-open") && !switcher.contains(event.target)) setOpen(false);
      },
      true,
    );
    document.addEventListener("keydown", (event) => {
      if (event.key !== "Escape") return;
      if (switcher.hasAttribute("data-fonts-open")) {
        setFontsOpen(false);
        fontNode.focus();
      } else if (switcher.hasAttribute("data-open")) {
        setOpen(false);
        toggle.focus();
      }
    });
    window.addEventListener("resize", restorePosition);

    restorePosition();
    markSelectedSwatch();
  }

  if (document.body) buildSwitcher();
  else document.addEventListener("DOMContentLoaded", buildSwitcher);
})();
