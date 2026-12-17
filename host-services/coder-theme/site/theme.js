/*
 * Coder theme switcher. Traefik adds this script to the <head> of every Coder
 * page, so the saved theme is applied before Coder renders and never flashes.
 * It then adds a floating button that can be dragged anywhere and opens a ring
 * of theme swatches, in the style of Hadar Weiss's "Pure CSS Circle Menu".
 * The last circle in the ring, "Aa", branches out into the font choices.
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
  const THEMES = [
    { id: "coder", name: "Coder default", colors: ["#09090b", "#3f3f46", "#a1a1aa", "#09090b"] },
    { id: "iris-glass-night", name: "Iris Glass Night", colors: ["#5b2bb5", "#2a2f8f", "#0e7c74", "#2dd4bf", "#5b2bb5"] },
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
  const RING_RADIUS = 72;
  const DEGREES_BETWEEN_SWATCHES = 48;
  // The font circles fan out this far from the "Aa" circle, away from the button.
  const BRANCH_RADIUS = 60;
  const DEGREES_BETWEEN_FONTS = 36;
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
  }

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

    /** Returns a circle button that shows "Aa" in family, with name as its label. */
    function makeTextCircle(className, name, family) {
      const circle = document.createElement("button");
      circle.type = "button";
      circle.className = `coder-theme-swatch coder-theme-text ${className}`;
      circle.title = name;
      circle.tabIndex = -1;
      circle.setAttribute("aria-label", name);
      circle.textContent = "Aa";
      circle.style.fontFamily = family;
      return circle;
    }

    const fontNode = makeTextCircle("coder-theme-ring coder-theme-font-node", "Choose a font", "inherit");
    fontNode.setAttribute("aria-expanded", "false");
    fontNode.addEventListener("click", () => setFontsOpen(!switcher.hasAttribute("data-fonts-open")));

    const fontOptions = FONTS.map((font) => {
      const option = makeTextCircle("coder-theme-branch", font.name, font.family);
      option.addEventListener("click", () => {
        writeStorage(FONT_KEY, font.id);
        applyFont(font);
        markSelectedSwatch();
      });
      return option;
    });

    const ringItems = [...swatches, fontNode];
    switcher.append(...fontOptions, ...ringItems, toggle);
    document.body.append(switcher);

    /** Sets aria-pressed on the swatch of the current theme and the circle of the current font only. */
    function markSelectedSwatch() {
      const { coderTheme, coderFont } = document.documentElement.dataset;
      swatches.forEach((swatch, index) => {
        swatch.setAttribute("aria-pressed", String(THEMES[index].id === coderTheme));
      });
      fontOptions.forEach((option, index) => {
        option.setAttribute("aria-pressed", String(FONTS[index].id === coderFont));
      });
    }

    /** Sets --offset-x and --offset-y on circle to the point at angle (radians) and radius from originX, originY. */
    function setOffset(circle, angle, radius, originX = 0, originY = 0) {
      circle.style.setProperty("--offset-x", `${originX + Math.cos(angle) * radius}px`);
      circle.style.setProperty("--offset-y", `${originY + Math.sin(angle) * radius}px`);
    }

    /** Returns count angles spread degreesApart around centerAngle, all in radians. */
    function fanAngles(count, centerAngle, degreesApart) {
      const spread = ((count - 1) * degreesApart * Math.PI) / 180;
      return Array.from({ length: count }, (_, index) => (count === 1 ? centerAngle : centerAngle - spread / 2 + (index * spread) / (count - 1)));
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
     * Fans the swatches out on an arc that faces the middle of the screen, so
     * the ring never runs off the edge wherever the button is dragged.
     */
    function layOutSwatches() {
      const rect = switcher.getBoundingClientRect();
      const towardCenter = Math.atan2(
        window.innerHeight / 2 - (rect.top + BUTTON_SIZE / 2),
        window.innerWidth / 2 - (rect.left + BUTTON_SIZE / 2),
      );
      const ringAngles = fanAngles(ringItems.length, towardCenter, DEGREES_BETWEEN_SWATCHES);
      ringItems.forEach((item, index) => setOffset(item, ringAngles[index], RING_RADIUS));

      // The font circles start on the "Aa" circle and fan out on its far side.
      const fontNodeAngle = ringAngles[ringAngles.length - 1];
      const fontNodeX = Math.cos(fontNodeAngle) * RING_RADIUS;
      const fontNodeY = Math.sin(fontNodeAngle) * RING_RADIUS;
      const branchAngles = fanAngles(fontOptions.length, fontNodeAngle, DEGREES_BETWEEN_FONTS);
      fontOptions.forEach((option, index) => {
        option.style.setProperty("--origin-x", `${fontNodeX}px`);
        option.style.setProperty("--origin-y", `${fontNodeY}px`);
        setOffset(option, branchAngles[index], BRANCH_RADIUS, fontNodeX, fontNodeY);
      });
    }

    /** Opens the font branch when open is true and closes it otherwise. */
    function setFontsOpen(open) {
      switcher.toggleAttribute("data-fonts-open", open);
      fontNode.setAttribute("aria-expanded", String(open));
      fontOptions.forEach((option, index) => {
        option.tabIndex = open ? 0 : -1;
        option.style.transitionDelay = open ? `${index * 40}ms` : "0ms";
      });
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
