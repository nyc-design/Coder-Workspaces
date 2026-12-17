/*
 * Coder theme switcher. Traefik adds this script to the <head> of every Coder
 * page, so the saved theme is applied before Coder renders and never flashes.
 * It then adds a floating button that can be dragged anywhere and opens a ring
 * of circles, in the style of Hadar Weiss's "Pure CSS Circle Menu". The main
 * ring holds Themes, Fonts, Motion, and links to Coder's workspaces and Agents
 * pages. Themes, Fonts and Motion each swap the ring for a ring of their
 * options, with a back circle, and put their own icon on the centre button.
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
    { id: "plus-glass-night", name: "Plus Glass Night", mode: "dark", colors: ["#050605", "#0b4d3d", "#03fcbe", "#050605"] },
    { id: "circuit-duo-night", name: "Circuit Duo Night", mode: "dark", colors: ["#050605", "#039dfc", "#050605", "#fc0339", "#050605"] },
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

  const MOTION_KEY = "coder-motion";
  const DEFAULT_MOTION = "glows";
  // The moving backgrounds. icon is the HTML on the motion's circle, and
  // swatch, when set, is that circle's background instead. renderBackdrop
  // builds each motion's shapes and base.css animates them.
  const MOTIONS = [
    {
      id: "glows",
      name: "Glows",
      icon: '<svg width="22" height="22" viewBox="0 0 24 24" aria-hidden="true"><circle cx="8" cy="9" r="5" fill="currentColor" opacity=".45"/><circle cx="15" cy="15" r="6" fill="currentColor" opacity=".3"/><circle cx="16" cy="7" r="3" fill="currentColor" opacity=".6"/></svg>',
    },
    {
      id: "bubbles",
      name: "Glass bubbles",
      icon: '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" aria-hidden="true"><circle cx="9" cy="15" r="5"/><circle cx="17" cy="8" r="3"/><circle cx="8" cy="5" r="1.5"/></svg>',
    },
    {
      id: "bokeh",
      name: "Bokeh",
      icon: '<svg width="22" height="22" viewBox="0 0 24 24" aria-hidden="true"><circle cx="8" cy="8" r="4" fill="currentColor" opacity=".8"/><circle cx="16" cy="10" r="3" fill="currentColor" opacity=".5"/><circle cx="11" cy="17" r="3.5" fill="currentColor" opacity=".65"/><circle cx="18" cy="18" r="2" fill="currentColor" opacity=".4"/></svg>',
    },
    {
      id: "color-shift",
      name: "Colour shift",
      icon: "",
      swatch: "linear-gradient(135deg, hsl(320 80% 55%), hsl(40 85% 55%), hsl(160 75% 45%), hsl(230 80% 60%))",
    },
    {
      id: "still",
      name: "Still",
      icon: '<svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><rect x="7" y="5" width="3.5" height="14" rx="1"/><rect x="13.5" y="5" width="3.5" height="14" rx="1"/></svg>',
    },
  ];
  // Glass bubbles: left (%), size (px), delay (s) and duration (s) of each
  // bubble, as in jspilka95's "Glassmorphism Animated" pen.
  const BUBBLES = [
    [25, 80, 0, 25],
    [10, 20, 2, 12],
    [70, 20, 4, 25],
    [40, 60, 0, 18],
    [65, 20, 0, 25],
    [75, 110, 3, 25],
    [35, 150, 7, 25],
    [50, 25, 15, 45],
    [20, 15, 2, 35],
    [85, 150, 0, 11],
  ];

  const BUTTON_SIZE = 44;
  // The inner ring's radius, the distance between rings, and the distance
  // between neighbouring circles on a ring, all in pixels.
  const RING_RADIUS = 64;
  const RING_GAP = 52;
  const CIRCLE_SPACING = 50;
  const MAX_RINGS = 4;
  // A single ring may grow to this radius, in SINGLE_RING_STEP pixel steps,
  // before the circles are split over several rings.
  const SINGLE_RING_MAX_RADIUS = RING_RADIUS + 2 * RING_GAP;
  const SINGLE_RING_STEP = 4;
  // A ring never spreads wider than this, so it still fans out from the button.
  const MAX_ARC_DEGREES = 200;
  const ARC_SAMPLE_DEGREES = 3;
  const SWATCH_SIZE = 40;
  const EDGE_GAP = 8;
  // A press that moves further than this many pixels is a drag, not a tap.
  const DRAG_THRESHOLD = 6;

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

  /** Returns the saved motion, or the DEFAULT_MOTION entry when none is saved or it no longer exists. */
  function savedMotion() {
    const motionId = readStorage(MOTION_KEY);
    return MOTIONS.find((motion) => motion.id === motionId) ?? MOTIONS.find((motion) => motion.id === DEFAULT_MOTION);
  }

  // Stops the colour-shift drawing loop, or null when it is not running.
  let stopColorShift = null;

  /**
   * Fills #coder-theme-backdrop with the elements of the current motion, so
   * only the chosen motion's elements exist and animate. Does nothing until
   * buildBackdrop has added the layer.
   */
  function renderBackdrop() {
    const backdrop = document.getElementById("coder-theme-backdrop");
    if (!backdrop) return;
    stopColorShift?.();
    stopColorShift = null;
    backdrop.replaceChildren();
    const motionId = document.documentElement.dataset.coderMotion;
    if (motionId === "glows") {
      for (let index = 0; index < 3; index++) backdrop.append(makeMotionItem("coder-theme-orb"));
    } else if (motionId === "bubbles") {
      // left (%), size (px), delay (s), duration (s) for each bubble, from the pen.
      // The delays are negative, so the bubbles are already rising when the page opens.
      for (const [left, size, delay, duration] of BUBBLES) {
        const bubble = makeMotionItem("coder-theme-bubble");
        Object.assign(bubble.style, { left: `${left}%`, width: `${size}px`, height: `${size}px`, animationDelay: `${-delay}s`, animationDuration: `${duration}s` });
        backdrop.append(bubble);
      }
    } else if (motionId === "bokeh") {
      // Each light circles a nearby point, as in the pen, with random placement.
      for (let index = 0; index < 20; index++) {
        const light = makeMotionItem("coder-theme-bokeh");
        const side = Math.random() < 0.5 ? -1 : 1;
        Object.assign(light.style, {
          left: `${Math.random() * 100}%`,
          top: `${Math.random() * 100}%`,
          color: `var(--coder-orb-${(index % 3) + 1})`,
          animationDuration: `${10 + Math.random() * 6}s`,
          animationDelay: `${-Math.random() * 16}s`,
          transformOrigin: `${Math.round(Math.random() * 50 - 25)}vw ${Math.round(Math.random() * 50 - 25)}vh`,
          boxShadow: `${side * 40}vmin 0 ${(5 + Math.random() * 10).toFixed(1)}vmin currentColor`,
        });
        backdrop.append(light);
      }
    } else if (motionId === "color-shift") {
      const canvas = document.createElement("canvas");
      canvas.className = "coder-theme-shift";
      backdrop.append(canvas);
      stopColorShift = startColorShift(canvas);
    }
  }

  /** Returns an empty element with className, for one moving shape of a motion. */
  function makeMotionItem(className) {
    const item = document.createElement("i");
    item.className = className;
    return item;
  }

  /**
   * Draws the colour shift on canvas: four pixels, each slowly turning
   * through the hues, which the browser stretches into a smooth gradient over
   * the screen. Returns a function that stops the drawing loop.
   */
  function startColorShift(canvas) {
    canvas.width = 2;
    canvas.height = 2;
    const context = canvas.getContext("2d");
    // Each pixel turns 12 to 30 degrees of hue per second, either way round.
    const pixels = [0, 1, 2, 3].map((index) => ({
      x: index % 2,
      y: Math.floor(index / 2),
      hue: Math.random() * 360,
      degreesPerSecond: (12 + Math.random() * 18) * (Math.random() < 0.5 ? -1 : 1),
    }));
    const reducedMotion = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
    let frame = 0;
    let lastTime = performance.now();
    const draw = (time) => {
      const seconds = (time - lastTime) / 1000;
      lastTime = time;
      // Light themes get pale colours, so dark text stays readable.
      const lightness = document.documentElement.classList.contains("light") ? 82 : 42;
      for (const pixel of pixels) {
        if (!reducedMotion) pixel.hue += pixel.degreesPerSecond * seconds;
        context.fillStyle = `hsl(${Math.round(pixel.hue)} 80% ${lightness}%)`;
        context.fillRect(pixel.x, pixel.y, 1, 1);
      }
      if (!reducedMotion) frame = requestAnimationFrame(draw);
    };
    draw(lastTime);
    return () => cancelAnimationFrame(frame);
  }

  /** Switches the background to motion and redraws the backdrop for it. */
  function applyMotion(motion) {
    document.documentElement.dataset.coderMotion = motion.id;
    renderBackdrop();
  }

  applyTheme(savedThemeId());
  applyFont(savedFont());
  applyMotion(savedMotion());


  const PALETTE_ICON =
    '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
    '<path d="M12 3a9 9 0 1 0 0 18c1.1 0 1.7-.8 1.7-1.7 0-.5-.2-.9-.5-1.2-.3-.3-.5-.7-.5-1.2 0-.9.8-1.7 1.7-1.7H16a5 5 0 0 0 5-5c0-4-4-7.2-9-7.2Z"/>' +
    '<circle cx="7.5" cy="11" r="1.2" fill="currentColor"/><circle cx="10" cy="7" r="1.2" fill="currentColor"/>' +
    '<circle cx="14.5" cy="7" r="1.2" fill="currentColor"/><circle cx="17" cy="11" r="1.2" fill="currentColor"/></svg>';
  const MENU_ICON =
    '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true">' +
    '<circle cx="12" cy="5" r="1.6" fill="currentColor"/><circle cx="12" cy="12" r="1.6" fill="currentColor"/><circle cx="12" cy="19" r="1.6" fill="currentColor"/>' +
    '<circle cx="5" cy="12" r="1.6" fill="currentColor"/><circle cx="19" cy="12" r="1.6" fill="currentColor"/></svg>';
  const WORKSPACES_ICON =
    '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
    '<rect x="3" y="4" width="18" height="7" rx="2"/><rect x="3" y="13" width="18" height="7" rx="2"/>' +
    '<path d="M7 7.5h.01M7 16.5h.01"/></svg>';
  const AGENTS_ICON =
    '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
    '<path d="M12 3l1.8 4.7L18.5 9.5l-4.7 1.8L12 16l-1.8-4.7L5.5 9.5l4.7-1.8Z"/><path d="M18.5 15.5l.8 2 2 .8-2 .8-.8 2-.8-2-2-.8 2-.8Z"/></svg>';
  const BACK_ICON =
    '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
    '<path d="M15 5l-7 7 7 7"/></svg>';
  const FONT_GLYPH = "Aa";
  const MOTION_ICON =
    '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true">' +
    '<path d="M3 9c2.5-3 5.5-3 8 0s5.5 3 8 0"/><path d="M3 15c2.5-3 5.5-3 8 0s5.5 3 8 0" opacity=".6"/></svg>';

  /** Adds the floating button and its menus to the page, once. */
  function buildSwitcher() {
    if (document.getElementById("coder-theme-switcher")) return;

    const switcher = document.createElement("div");
    switcher.id = "coder-theme-switcher";

    const toggle = document.createElement("button");
    toggle.type = "button";
    toggle.className = "coder-theme-toggle";
    toggle.title = "Menu";
    toggle.setAttribute("aria-label", "Open the theme menu");
    toggle.setAttribute("aria-expanded", "false");

    /**
     * Returns a circle for the menu named menu. tag is "button", or "a" for a
     * link. label is the tooltip and screen-reader name. content is HTML for
     * the circle's face, such as an icon. extraClass adds a CSS class.
     */
    function makeCircle(menu, tag, label, content, extraClass = "coder-theme-node") {
      const circle = document.createElement(tag);
      if (tag === "button") circle.type = "button";
      circle.className = `coder-theme-swatch coder-theme-ring ${extraClass}`;
      circle.dataset.menu = menu;
      circle.title = label;
      circle.tabIndex = -1;
      circle.setAttribute("aria-label", label);
      circle.innerHTML = content;
      return circle;
    }

    // The main menu: Themes, Fonts and Motion open their own ring, and the two
    // links go to Coder's workspaces list and Agents page.
    const themesNode = makeCircle("main", "button", "Themes", PALETTE_ICON);
    const fontsNode = makeCircle("main", "button", "Fonts", FONT_GLYPH);
    const motionNode = makeCircle("main", "button", "Motion", MOTION_ICON);
    motionNode.addEventListener("click", () => setMenu("motion"));
    const workspacesLink = makeCircle("main", "a", "Workspaces", WORKSPACES_ICON);
    workspacesLink.href = "/workspaces";
    const agentsLink = makeCircle("main", "a", "Agents", AGENTS_ICON);
    agentsLink.href = "/agents";
    themesNode.addEventListener("click", () => setMenu("themes"));
    fontsNode.addEventListener("click", () => setMenu("fonts"));

    const swatches = THEMES.map((theme) => {
      const swatch = makeCircle("themes", "button", theme.name, "", "coder-theme-option");
      swatch.style.background = `conic-gradient(${theme.colors.join(", ")})`;
      swatch.addEventListener("click", () => {
        writeStorage(THEME_KEY, theme.id);
        applyTheme(theme.id);
        markSelected();
      });
      return swatch;
    });

    // Each font circle shows "Aa" in that font, so the ring doubles as a preview.
    const fontOptions = FONTS.map((font) => {
      const option = makeCircle("fonts", "button", font.name, FONT_GLYPH, "coder-theme-node coder-theme-option");
      option.style.fontFamily = font.family;
      option.addEventListener("click", () => {
        writeStorage(FONT_KEY, font.id);
        applyFont(font);
        markSelected();
      });
      return option;
    });

    const motionOptions = MOTIONS.map((motion) => {
      const option = makeCircle("motion", "button", motion.name, motion.icon, "coder-theme-node coder-theme-option");
      option.dataset.motion = motion.id;
      if (motion.swatch) option.style.background = motion.swatch;
      option.addEventListener("click", () => {
        writeStorage(MOTION_KEY, motion.id);
        applyMotion(motion);
        markSelected();
      });
      return option;
    });

    // The back circle comes first in each sub-menu, so it sits on the inner
    // ring nearest the button.
    const makeBackCircle = (menu) => {
      const back = makeCircle(menu, "button", "Back", BACK_ICON, "coder-theme-node coder-theme-back");
      back.addEventListener("click", () => setMenu("main"));
      return back;
    };

    // Each menu's circles, and the face the centre button shows while it is open.
    const menus = {
      main: { items: [themesNode, fontsNode, motionNode, workspacesLink, agentsLink], face: MENU_ICON, opener: null },
      themes: { items: [makeBackCircle("themes"), ...swatches], face: PALETTE_ICON, opener: themesNode },
      fonts: { items: [makeBackCircle("fonts"), ...fontOptions], face: FONT_GLYPH, opener: fontsNode },
      motion: { items: [makeBackCircle("motion"), ...motionOptions], face: MOTION_ICON, opener: motionNode },
    };
    const allCircles = Object.values(menus).flatMap((menu) => menu.items);

    switcher.dataset.menu = "main";
    toggle.innerHTML = MENU_ICON;
    switcher.append(...allCircles, toggle);
    document.body.append(switcher);

    /** Sets aria-pressed on the current theme's, font's and motion's circles only, and shows the current font on the Fonts circle. */
    function markSelected() {
      const { coderTheme, coderFont, coderMotion } = document.documentElement.dataset;
      motionOptions.forEach((option, index) => {
        option.setAttribute("aria-pressed", String(MOTIONS[index].id === coderMotion));
      });
      swatches.forEach((swatch, index) => {
        swatch.setAttribute("aria-pressed", String(THEMES[index].id === coderTheme));
      });
      fontOptions.forEach((option, index) => {
        option.setAttribute("aria-pressed", String(FONTS[index].id === coderFont));
      });
      fontsNode.style.fontFamily = savedFont().family;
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
     * Places the circles in items on rings around the button. Each ring is an
     * arc that faces the middle of the screen and only covers the part of the
     * ring that is on screen. The circles sit CIRCLE_SPACING pixels apart.
     * One ring is preferred: the ring grows, up to SINGLE_RING_MAX_RADIUS,
     * until every circle fits on it. For example, six circles beside the
     * right edge fit on one ring of radius 80. Only when no single ring fits
     * is the inner ring filled first and the rest put on the next ring out.
     */
    function layOutCircles(items) {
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

      /** Returns how many circles fit on arc, the [start, end] angles of a ring at radius. */
      const capacityOf = ([start, end], radius) => Math.floor((end - start) / (CIRCLE_SPACING / radius)) + 1;

      /** Places ringItems on arc at radius, centred on towardCenter and slid along the arc so none leave it. */
      function placeOnRing(ringItems, [start, end], radius) {
        const angleApart = CIRCLE_SPACING / radius;
        const spread = (ringItems.length - 1) * angleApart;
        const middle = Math.min(Math.max(towardCenter, start + spread / 2), end - spread / 2);
        ringItems.forEach((item, index) => {
          const angle = middle - spread / 2 + index * angleApart;
          item.style.setProperty("--offset-x", `${Math.cos(angle) * radius}px`);
          item.style.setProperty("--offset-y", `${Math.sin(angle) * radius}px`);
        });
      }

      for (let radius = RING_RADIUS; radius <= SINGLE_RING_MAX_RADIUS; radius += SINGLE_RING_STEP) {
        const arc = visibleArc(radius);
        if (arc && capacityOf(arc, radius) >= items.length) {
          placeOnRing(items, arc, radius);
          return;
        }
      }

      let placed = 0;
      for (let ring = 0; placed < items.length && ring < MAX_RINGS; ring++) {
        const radius = RING_RADIUS + ring * RING_GAP;
        const arc = visibleArc(radius);
        if (!arc) continue;
        // The last ring that is allowed takes everything left, even if crowded.
        const count = ring === MAX_RINGS - 1 ? items.length - placed : Math.min(capacityOf(arc, radius), items.length - placed);
        placeOnRing(items.slice(placed, placed + count), arc, radius);
        placed += count;
      }
    }

    /**
     * Shows the ring of the menu named menuName ("main", "themes" or "fonts")
     * and puts that menu's face on the centre button. The previous ring folds
     * back behind the button while the new one springs out.
     */
    function setMenu(menuName) {
      const menu = menus[menuName];
      layOutCircles(menu.items);
      markSelected();
      switcher.dataset.menu = menuName;
      toggle.innerHTML = menu.face;
      toggle.title = menuName === "main" ? "Close" : "Back";
      const isOpen = switcher.hasAttribute("data-open");
      allCircles.forEach((circle) => {
        // base.css brings out only the circles marked data-current.
        circle.toggleAttribute("data-current", circle.dataset.menu === menuName);
        circle.tabIndex = isOpen && circle.dataset.menu === menuName ? 0 : -1;
        circle.style.transitionDelay = "0ms";
      });
      // Stagger the pop-out of the new ring.
      menu.items.forEach((circle, index) => {
        circle.style.transitionDelay = `${index * 45}ms`;
      });
    }

    /** Opens the main ring when open is true, and closes the menu otherwise. */
    function setOpen(open) {
      switcher.toggleAttribute("data-open", open);
      toggle.setAttribute("aria-expanded", String(open));
      setMenu("main");
      if (!open) toggle.title = "Menu";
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

    /** Goes back one level: from a sub-menu to the main ring, and from the main ring to closed. */
    function goBack() {
      const opener = menus[switcher.dataset.menu].opener;
      if (opener) {
        setMenu("main");
        opener.focus({ preventScroll: true });
      } else {
        setOpen(false);
        toggle.focus({ preventScroll: true });
      }
    }

    // A tap or the keyboard opens the menu, or goes back one level when it is
    // open. The click that ends a drag does neither.
    toggle.addEventListener("click", () => {
      if (suppressNextClick) {
        suppressNextClick = false;
        return;
      }
      if (switcher.hasAttribute("data-open")) goBack();
      else setOpen(true);
    });

    document.addEventListener(
      "pointerdown",
      (event) => {
        if (switcher.hasAttribute("data-open") && !switcher.contains(event.target)) setOpen(false);
      },
      true,
    );
    document.addEventListener("keydown", (event) => {
      if (event.key === "Escape" && switcher.hasAttribute("data-open")) goBack();
    });
    window.addEventListener("resize", restorePosition);

    restorePosition();
    markSelected();
  }

  /**
   * Adds the fixed layer behind the page that holds the moving background,
   * once, and fills it for the current motion. Each theme colours the shapes
   * with --coder-orb-1 to --coder-orb-3.
   */
  function buildBackdrop() {
    if (document.getElementById("coder-theme-backdrop")) return;
    const backdrop = document.createElement("div");
    backdrop.id = "coder-theme-backdrop";
    backdrop.setAttribute("aria-hidden", "true");
    document.body.prepend(backdrop);
    renderBackdrop();
  }

  const buildPage = () => {
    buildBackdrop();
    buildSwitcher();
  };
  if (document.body) buildPage();
  else document.addEventListener("DOMContentLoaded", buildPage);
})();
