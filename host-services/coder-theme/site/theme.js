/*
 * Coder theme switcher. Traefik adds this script to the <head> of every Coder
 * page, so the saved theme is applied before Coder renders and never flashes.
 * It then adds a floating button that can be dragged anywhere and opens a ring
 * of theme swatches, in the style of Hadar Weiss's "Pure CSS Circle Menu".
 *
 * To add a theme, add site/themes/<id>.css with every rule scoped to
 * html[data-coder-theme="<id>"], then add an entry to THEMES below.
 */
(() => {
  const THEME_KEY = "coder-theme";
  const POSITION_KEY = "coder-theme-button-position";
  const DEFAULT_THEME = "iris-glass-night";
  // colors draws the swatch: a conic gradient of the theme's main colours.
  const THEMES = [
    { id: "coder", name: "Coder default", colors: ["#09090b", "#3f3f46", "#a1a1aa", "#09090b"] },
    { id: "iris-glass-night", name: "Iris Glass Night", colors: ["#5b2bb5", "#2a2f8f", "#0e7c74", "#2dd4bf", "#5b2bb5"] },
  ];

  const BUTTON_SIZE = 44;
  const RING_RADIUS = 72;
  const DEGREES_BETWEEN_SWATCHES = 48;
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

  applyTheme(savedThemeId());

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
      swatch.className = "coder-theme-swatch";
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

    switcher.append(...swatches, toggle);
    document.body.append(switcher);

    /** Sets aria-pressed on the swatch of the current theme only. */
    function markSelectedSwatch() {
      const currentThemeId = document.documentElement.dataset.coderTheme;
      swatches.forEach((swatch, index) => {
        swatch.setAttribute("aria-pressed", String(THEMES[index].id === currentThemeId));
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
     * Fans the swatches out on an arc that faces the middle of the screen, so
     * the ring never runs off the edge wherever the button is dragged.
     */
    function layOutSwatches() {
      const rect = switcher.getBoundingClientRect();
      const towardCenter = Math.atan2(
        window.innerHeight / 2 - (rect.top + BUTTON_SIZE / 2),
        window.innerWidth / 2 - (rect.left + BUTTON_SIZE / 2),
      );
      const spread = ((swatches.length - 1) * DEGREES_BETWEEN_SWATCHES * Math.PI) / 180;
      swatches.forEach((swatch, index) => {
        const angle = swatches.length === 1 ? towardCenter : towardCenter - spread / 2 + (index * spread) / (swatches.length - 1);
        swatch.style.setProperty("--offset-x", `${Math.cos(angle) * RING_RADIUS}px`);
        swatch.style.setProperty("--offset-y", `${Math.sin(angle) * RING_RADIUS}px`);
      });
    }

    /** Opens the ring when open is true and closes it otherwise. */
    function setOpen(open) {
      if (open) {
        layOutSwatches();
        markSelectedSwatch();
      }
      switcher.toggleAttribute("data-open", open);
      toggle.setAttribute("aria-expanded", String(open));
      swatches.forEach((swatch, index) => {
        swatch.tabIndex = open ? 0 : -1;
        // Stagger the pop-out, and close all swatches together.
        swatch.style.transitionDelay = open ? `${index * 45}ms` : "0ms";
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
      if (event.key === "Escape" && switcher.hasAttribute("data-open")) {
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
