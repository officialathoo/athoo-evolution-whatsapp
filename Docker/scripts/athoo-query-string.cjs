const { readFileSync, writeFileSync } = require("node:fs");
const { createRequire } = require("node:module");

const requireFromMinio = createRequire(require.resolve("minio"));
const entry = requireFromMinio.resolve("query-string");
const source = readFileSync(entry, "utf8");
const original = "const decodeComponent = require('decode-uri-component');";
const updated = "const { default: decodeComponent } = require('decode-uri-component');";

if (!source.includes(original)) {
  throw new Error("Unexpected query-string decoder import");
}
writeFileSync(entry, source.replace(original, updated));
