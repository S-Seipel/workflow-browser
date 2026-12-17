#!/usr/bin/env node
// Dependency-free regression tests for the actual injected script.
// This DOM fixture checks scope and reversibility, not browser CSS rendering.
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const project = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const resource = (name) => path.join(project, "Sources/WorkflowsBrowser/Resources", name);
const template = fs.readFileSync(resource("GoogleSearchAppearance.js"), "utf8");
const css = fs.readFileSync(resource("GoogleSearchDark.css"), "utf8");
const marker = "data-workflow-google-search-dark";
let checks = 0;

class Events {
  listeners = new Map();
  addEventListener(type, listener, options = {}) {
    const list = this.listeners.get(type) ?? [];
    list.push({ listener, once: options.once === true });
    this.listeners.set(type, list);
  }
  emit(type) {
    const list = [...(this.listeners.get(type) ?? [])];
    this.listeners.set(type, list.filter((entry) => !entry.once));
    for (const entry of list) entry.listener();
  }
  count(type) { return (this.listeners.get(type) ?? []).length; }
}

class Element {
  constructor(tag, attributes = {}, text = "") {
    this.tagName = tag.toUpperCase();
    this.attributes = new Map(Object.entries(attributes));
    this.textContent = text;
    this.parentNode = null;
    this.children = [];
    this.value = "";
  }
  set id(value) { this.setAttribute("id", value); }
  get id() { return this.getAttribute("id") ?? ""; }
  getAttribute(name) { return this.attributes.get(name) ?? null; }
  setAttribute(name, value) { this.attributes.set(name, String(value)); }
  removeAttribute(name) { this.attributes.delete(name); }
  appendChild(child) {
    child.remove();
    this.children.push(child);
    child.parentNode = this;
    return child;
  }
  remove() {
    if (this.parentNode) {
      this.parentNode.children = this.parentNode.children.filter((child) => child !== this);
      this.parentNode = null;
    }
  }
  snapshot() {
    return { tag: this.tagName, attrs: [...this.attributes], text: this.textContent,
      value: this.value, children: this.children.map((child) => child.snapshot()) };
  }
}

function fixture(url, { enabled = true, early = false, subframe = false, constructed = false, rejectSheet = false } = {}) {
  const events = new Events();
  const document = new Events();
  const location = { href: url };
  const root = new Element("html", { lang: "es" });
  const head = root.appendChild(new Element("head"));
  const siteStyle = head.appendChild(new Element("style", { nonce: "original" }, "body { color: black; }"));
  const body = root.appendChild(new Element("body"));
  body.appendChild(new Element("h3", {}, "Resultado original"));
  const anchor = body.appendChild(new Element("a", { href: "https://example.com/?q=hola" }, "Abrir resultado"));
  const input = body.appendChild(new Element("input", { name: "q", type: "text" }));
  input.value = "hola con un borrador sin enviar";
  for (const tag of ["img", "video", "canvas", "svg"]) {
    body.appendChild(new Element(tag, { "data-original": "unchanged", style: "color: red; background: white;" }));
  }
  document.documentElement = early ? null : root;
  document.head = early ? null : head;
  document.readyState = "loading";
  document.createdStyles = [];
  const originalSheet = { owner: "site", text: "body { font-size: 16px; }" };
  if (constructed) document.adoptedStyleSheets = [originalSheet];
  document.createElement = (tag) => {
    assert.equal(tag, "style", "the theme must only create a style element");
    const node = new Element(tag);
    document.createdStyles.push(node);
    return node;
  };
  const forbidden = () => { throw new Error("Unexpected network, storage, timer or history access"); };
  Object.defineProperty(document, "cookie", { get: forbidden, set: forbidden });
  const context = vm.createContext({
    URL, Set, document, location,
    addEventListener: events.addEventListener.bind(events),
    setTimeout: forbidden, setInterval: forbidden, requestAnimationFrame: forbidden,
    fetch: forbidden, XMLHttpRequest: forbidden, MutationObserver: forbidden,
    localStorage: new Proxy({}, { get: forbidden, set: forbidden }),
    sessionStorage: new Proxy({}, { get: forbidden, set: forbidden }),
    history: { pushState: forbidden, replaceState: forbidden }
  });
  if (constructed) context.CSSStyleSheet = class {
    replaceSync(text) {
      if (rejectSheet) throw new Error("Constructed sheet unavailable");
      this.text = text;
    }
  };
  vm.runInContext(subframe ? "globalThis.top = {};" : "globalThis.top = globalThis;", context);
  const source = template
    .replace("__WORKFLOW_SEARCH_DARK_ENABLED__", String(enabled))
    .replace("__WORKFLOW_SEARCH_DARK_CSS__", JSON.stringify(css));
  const before = body.snapshot();
  const execute = () => vm.runInContext(source, context, { timeout: 1000 });
  execute();
  const styles = () => document.createdStyles.filter((style) => style.parentNode !== null);
  const set = (value) => context.__workflowSetGoogleSearchDark(value);
  return { context, document, root, head, body, anchor, input, siteStyle,
    before, styles, set, execute, events, location, originalSheet };
}

function check(name, work) {
  work();
  checks += 1;
  console.log(`PASS ${name}`);
}

const allowed = [
  "https://www.google.com/search?q=hola",
  "https://google.com/",
  "https://www.google.com/webhp?hl=es",
  "https://www.google.com.ar/search?q=hola&tbm=isch",
  "https://google.com.ar/",
  "https://www.google.com/search/?q=hola#results",
  "https://WWW.GOOGLE.COM:443/search?q=hola"
];
for (const url of allowed) check(`allowed search: ${url}`, () => {
  const f = fixture(url);
  assert.equal(f.root.getAttribute(marker), "on");
  assert.equal(f.styles().length, 1);
  assert.equal(f.styles()[0].textContent, css);
  assert.deepEqual(f.body.snapshot(), f.before);
});

const denied = [
  "http://www.google.com/search?q=hola",
  "https://www.google.com.evil.example/search",
  "https://evilgoogle.com/search",
  "https://accounts.google.com/",
  "https://consent.google.com/",
  "https://mail.google.com/",
  "https://drive.google.com/",
  "https://maps.google.com/",
  "https://www.google.com/maps",
  "https://www.google.com/preferences",
  "https://www.google.com/sorry/index",
  "https://www.google.com/recaptcha/api2/anchor",
  "https://www.google.com/url?q=https://example.com",
  "https://www.google.com/searching",
  "https://www.google.com/search//",
  "https://www.google.es/search?q=hola",
  "https://www.google.com:8443/search",
  "https://user:password@www.google.com/search",
  "https://github.com/search?q=google.com",
  "about:blank",
  "file:///search",
  "not a URL"
];
for (const url of denied) check(`untouched page: ${url}`, () => {
  const f = fixture(url);
  f.set(true);
  assert.equal(f.root.getAttribute(marker), null);
  assert.equal(f.styles().length, 0);
  assert.equal(f.document.createdStyles.length, 0);
  assert.deepEqual(f.body.snapshot(), f.before);
});

check("disabled preference; enable, repeat and disable without altering content", () => {
  const f = fixture(allowed[0], { enabled: false });
  assert.equal(f.styles().length, 0);
  f.set(true);
  const style = f.styles()[0];
  for (let i = 0; i < 5; i += 1) f.set(true);
  assert.equal(f.styles().length, 1);
  assert.equal(f.styles()[0], style);
  f.set(false);
  f.set(false);
  assert.equal(f.styles().length, 0);
  assert.equal(f.root.getAttribute(marker), null);
  assert.equal(f.siteStyle.parentNode, f.head);
  assert.equal(f.siteStyle.textContent, "body { color: black; }");
  assert.deepEqual(f.body.snapshot(), f.before);
});

check("duplicate bootstrap does not duplicate styles or event listeners", () => {
  const f = fixture(allowed[0]);
  const setter = f.context.__workflowSetGoogleSearchDark;
  f.execute();
  assert.equal(f.context.__workflowSetGoogleSearchDark, setter);
  assert.equal(f.styles().length, 1);
  assert.equal(f.events.count("popstate"), 1);
  assert.equal(f.events.count("hashchange"), 1);
  assert.equal(f.document.count("DOMContentLoaded"), 1);
});

check("native URL synchronization removes theme outside search and restores it on return", () => {
  const f = fixture(allowed[0]);
  f.location.href = "https://www.google.com/preferences";
  f.set(true);
  assert.equal(f.styles().length, 0);
  assert.equal(f.root.getAttribute(marker), null);
  f.location.href = allowed[0];
  f.set(true);
  assert.equal(f.styles().length, 1);
  assert.equal(f.root.getAttribute(marker), "on");
  assert.deepEqual(f.body.snapshot(), f.before);
});

check("history events recheck the current URL without modifying history methods", () => {
  const f = fixture(allowed[0]);
  const style = f.styles()[0];
  f.events.emit("hashchange");
  assert.equal(f.styles()[0], style);
  f.location.href = "https://www.google.com/sorry/index";
  f.events.emit("popstate");
  assert.equal(f.styles().length, 0);
  f.location.href = allowed[0];
  f.events.emit("popstate");
  assert.equal(f.styles().length, 1);
});

check("document-start before the root exists applies once at DOMContentLoaded", () => {
  const f = fixture(allowed[0], { early: true });
  assert.equal(f.styles().length, 0);
  f.document.documentElement = f.root;
  f.document.head = f.head;
  f.document.emit("DOMContentLoaded");
  assert.equal(f.styles().length, 1);
  assert.equal(f.document.count("DOMContentLoaded"), 0);
});

check("disabling before DOMContentLoaded remains disabled", () => {
  const f = fixture(allowed[0], { early: true });
  f.set(false);
  f.document.documentElement = f.root;
  f.document.head = f.head;
  f.document.emit("DOMContentLoaded");
  assert.equal(f.styles().length, 0);
  assert.equal(f.root.getAttribute(marker), null);
});

check("head-less document start uses the root without changing body content", () => {
  const f = fixture(allowed[0], { enabled: false });
  f.document.head = null;
  f.set(true);
  assert.equal(f.styles()[0].parentNode, f.root);
  f.set(false);
  assert.deepEqual(f.body.snapshot(), f.before);
});

check("pre-existing root attribute is restored on disable", () => {
  const f = fixture(allowed[0], { enabled: false });
  f.root.setAttribute(marker, "page-owned-value");
  f.set(true);
  assert.equal(f.root.getAttribute(marker), "on");
  f.set(false);
  assert.equal(f.root.getAttribute(marker), "page-owned-value");
});

check("a subframe is not initialized", () => {
  const f = fixture(allowed[0], { subframe: true });
  assert.equal(f.context.__workflowSetGoogleSearchDark, undefined);
  assert.equal(f.styles().length, 0);
});

check("constructed stylesheets preserve site sheets and cleanly disable", () => {
  const f = fixture(allowed[0], { constructed: true });
  assert.equal(f.styles().length, 0);
  assert.equal(f.document.createdStyles.length, 0);
  assert.equal(f.document.adoptedStyleSheets.length, 2);
  const theme = f.document.adoptedStyleSheets[1];
  assert.equal(theme.text, css);
  f.set(true);
  assert.equal(f.document.adoptedStyleSheets.length, 2);
  assert.equal(f.document.adoptedStyleSheets[1], theme);
  f.set(false);
  assert.equal(f.document.adoptedStyleSheets.length, 1);
  assert.equal(f.document.adoptedStyleSheets[0], f.originalSheet);
  assert.equal(f.root.getAttribute(marker), null);
  assert.deepEqual(f.body.snapshot(), f.before);
});

check("native synchronization restores only the removed constructed theme sheet", () => {
  const f = fixture(allowed[0], { constructed: true });
  const theme = f.document.adoptedStyleSheets[1];
  const extra = { owner: "later-site-sheet" };
  f.document.adoptedStyleSheets = [f.originalSheet, extra];
  f.set(true);
  assert.equal(f.document.adoptedStyleSheets.length, 3);
  assert.equal(f.document.adoptedStyleSheets[2], theme);
  f.set(false);
  assert.equal(f.document.adoptedStyleSheets.length, 2);
  assert.equal(f.document.adoptedStyleSheets[0], f.originalSheet);
  assert.equal(f.document.adoptedStyleSheets[1], extra);
});

check("unavailable constructed sheet uses an ordinary style without changing CSP", () => {
  const f = fixture(allowed[0], { constructed: true, rejectSheet: true });
  assert.equal(f.styles().length, 1);
  assert.equal(f.document.adoptedStyleSheets.length, 1);
  assert.equal(f.document.adoptedStyleSheets[0], f.originalSheet);
  assert.equal(f.siteStyle.getAttribute("nonce"), "original");
  f.set(false);
  assert.equal(f.styles().length, 0);
});

check("palette has no external resources, image inversion or layout declarations", () => {
  assert.ok(template.startsWith("// workflow-google-search-appearance-v1\n"));
  const declarations = css.replace(/\/\*[\s\S]*?\*\//g, "");
  assert.doesNotMatch(declarations, /@import|url\s*\(|\bfilter\s*:|\binvert\s*\(/i);
  assert.doesNotMatch(declarations, /(?:^|[;{])\s*(?:display|position|width|height|padding|margin|font-size|transform|visibility|content)\s*:/im);
  const positiveSelectors = declarations.replace(/:not\([^)]*\)/g, "");
  assert.doesNotMatch(positiveSelectors, /(?:^|,)\s*(?:img|svg|video|canvas|picture)(?:\s|,|\{)/im);
});

console.log(`Google Search appearance: ${checks} checks passed. Native WebKit and visual acceptance remain required.`);
