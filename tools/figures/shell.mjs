import { mkdirSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const HOME = process.env.ANATOMY_HOME || join(homedir(), ".claude/skills/anatomy");
const OUT = join(dirname(fileURLToPath(import.meta.url)), "../../public/figures");
const { kitScript } = await import(join(HOME, "scripts/inline-kit.mjs"));

export const k = await import(join(HOME, "kit/iso-kit.mjs"));
export const locale = process.argv[2] === "en" ? "en" : "ru";
export const decimal = (text) => (locale === "ru" ? text.replace(/(\d)\.(\d)/g, "$1,$2") : text);

const NOTICE = "<!-- Drawn with Anatomy, MIT License, Copyright (c) 2026 Ryan: github.com/wheresryan22/anatomy. Source: tools/figures. -->";
const CSS = "html,body{background:transparent}.iso-page{width:100%;margin:0}.iso-figure{margin:0}.iso-plate{box-shadow:none}";
const EMBED = `
const host = window.frameElement;
if (host) {
  const root = parent.document.documentElement;
  const sync = () => {
    const theme = root.dataset.theme === "light" ? "light" : "dark";
    document.body.dataset.theme = theme;
    document.documentElement.style.colorScheme = theme;
  };
  sync();
  new MutationObserver(sync).observe(root, { attributes: true, attributeFilter: ["data-theme"] });
  new ResizeObserver(() => { host.style.blockSize = document.body.offsetHeight + host.offsetHeight - host.clientHeight + "px"; }).observe(document.body);
}
`;

// Middleware that injects before </body> (rack-mini-profiler) must not find one inside the script.
const inert = (script) => script.replace(/<\/(body|head|html)/gi, "<\\/$1");

export function publish(slug, { title, body, script, css = "" }) {
  const page = k
    .pageHtml({ title, body: `<style>${css}${CSS}</style>${body}`, script: inert(kitScript() + script + EMBED) })
    .replace('<html lang="en">', `${NOTICE}<html lang="${locale}">`);
  mkdirSync(OUT, { recursive: true });
  writeFileSync(join(OUT, `${slug}.${locale}.html`), page);
  console.log("wrote", `public/figures/${slug}.${locale}.html`);
}
