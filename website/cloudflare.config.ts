import { defineConfig } from "cf/config";

// Static site: no Worker script. The files come from docs/ (see "deploy" in package.json).
export default defineConfig({
  worker: {
    name: "athevia-website",
    compatibilityDate: "2026-12-01",
    assets: { notFoundHandling: "404-page" },
    domains: ["athevia.whomayank.com"],
    workersDev: false,
    previewUrls: false,
  },
});
