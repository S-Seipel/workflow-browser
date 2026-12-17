// workflow-google-search-appearance-v1
(function () {
  "use strict";

  // Swift injects this script only in the main frame and in WKContentWorld's
  // isolated defaultClient world. Keep an additional frame guard here.
  if (globalThis.top !== globalThis) return;

  const initialEnabled = __WORKFLOW_SEARCH_DARK_ENABLED__;
  const stylesheet = __WORKFLOW_SEARCH_DARK_CSS__;
  const setterName = "__workflowSetGoogleSearchDark";

  // A native preference update normally calls the setter, not this bootstrap.
  // An accidental second bootstrap must not duplicate styles or listeners.
  if (typeof globalThis[setterName] === "function") {
    globalThis[setterName](initialEnabled);
    return;
  }

  const attribute = "data-workflow-google-search-dark";
  const styleID = "workflow-google-search-dark-style";
  const allowedHosts = new Set([
    "google.com", "www.google.com", "google.com.ar", "www.google.com.ar"
  ]);
  const allowedPaths = new Set(["/", "/search", "/webhp"]);
  let enabled = initialEnabled === true;
  let ownedStyle = null;
  let ownedSheet = null;
  let useStyleElement = false;
  let markedRoot = null;
  let previousAttribute = null;

  function isSearchPage() {
    try {
      const url = new URL(globalThis.location.href);
      const path = url.pathname.length > 1 && url.pathname.endsWith("/")
        ? url.pathname.slice(0, -1) : url.pathname;
      return url.protocol === "https:" && allowedHosts.has(url.hostname)
        && !url.port && !url.username && !url.password && allowedPaths.has(path);
    } catch (_) {
      return false;
    }
  }

  function removeTheme() {
    if (ownedSheet !== null) {
      document.adoptedStyleSheets = document.adoptedStyleSheets.filter(function (sheet) {
        return sheet !== ownedSheet;
      });
      ownedSheet = null;
    }
    if (ownedStyle !== null) {
      ownedStyle.remove();
      ownedStyle = null;
    }
    if (markedRoot !== null && markedRoot.getAttribute(attribute) === "on") {
      if (previousAttribute === null) markedRoot.removeAttribute(attribute);
      else markedRoot.setAttribute(attribute, previousAttribute);
    }
    markedRoot = null;
    previousAttribute = null;
  }

  function synchronize() {
    const root = document.documentElement;
    if (!enabled || !isSearchPage() || root === null) {
      removeTheme();
      return;
    }
    if (markedRoot !== root) {
      removeTheme();
      markedRoot = root;
      previousAttribute = root.getAttribute(attribute);
    }
    if (root.getAttribute(attribute) !== "on") root.setAttribute(attribute, "on");
    // Constructed stylesheets avoid depending on inline <style> permission.
    // They are supported by the app's macOS 14+ WebKit baseline. Preserve all
    // site-owned sheets and remove only our own sheet when disabling the theme.
    if (!useStyleElement && typeof CSSStyleSheet === "function"
        && "adoptedStyleSheets" in document) {
      try {
        if (ownedSheet === null) {
          const sheet = new CSSStyleSheet();
          sheet.replaceSync(stylesheet);
          document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
          ownedSheet = sheet;
        } else if (!document.adoptedStyleSheets.includes(ownedSheet)) {
          document.adoptedStyleSheets = [...document.adoptedStyleSheets, ownedSheet];
        }
        return;
      } catch (_) {
        // Older/restricted engines may expose the API without accepting a
        // constructed sheet. Do not alter CSP; fall back to a normal style.
        useStyleElement = true;
      }
    }
    if (ownedStyle === null) {
      ownedStyle = document.createElement("style");
      ownedStyle.id = styleID;
      ownedStyle.textContent = stylesheet;
    }
    // At document start <head> may not exist yet. A style in <html> also
    // applies to elements parsed later, without polling or walking the DOM.
    if (ownedStyle.parentNode === null) {
      (document.head || root).appendChild(ownedStyle);
    }
  }

  globalThis[setterName] = function (requestedEnabled) {
    enabled = requestedEnabled === true;
    synchronize();
  };

  globalThis.addEventListener("popstate", synchronize);
  globalThis.addEventListener("hashchange", synchronize);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", synchronize, { once: true });
  }
  // Native URL observation also calls the setter after same-document
  // pushState/replaceState changes. Google history methods are never patched.
  synchronize();
})();
