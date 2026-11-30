import { miniWindowBundle } from "./scripts/vite/mini-bundle.ts";
import { fileURLToPath } from "node:url";
import { defineConfig } from "vite";
import vue from "@vitejs/plugin-vue";
import { vueFeatureFlags } from "./scripts/vue/features.ts";
import { preserveHtmlScripts, ordinaryTypeScriptScripts } from "./scripts/vite/preserve-html.ts";

const ui = fileURLToPath(new URL("./ui-frozen/", import.meta.url));

export default defineConfig({
  root: "ui-frozen",
  base: "./",
  publicDir: false,
  clearScreen: false,
  plugins: [preserveHtmlScripts(), ordinaryTypeScriptScripts(), vue(), miniWindowBundle()],
  define: vueFeatureFlags,
  server: { port: 1420, strictPort: true, host: true, allowedHosts: true, hmr: { protocol: "ws", host: "192.168.31.15", port: 1420 } },
  envPrefix: ["VITE_", "TAURI_ENV_*"],
  build: {
    outDir: "../dist-shell",
    emptyOutDir: true,
    modulePreload: false,
    minify: false,
    target: "esnext",
    sourcemap: false,
    rolldownOptions: { input: { main: `${ui}index.html` } },
  },
});

