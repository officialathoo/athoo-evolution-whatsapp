const { readFileSync, writeFileSync } = require("node:fs");
const { createRequire } = require("node:module");
const { dirname, join } = require("node:path");

const minioEntry = require.resolve("minio");
const requireFromMinio = createRequire(minioEntry);
const entry = requireFromMinio.resolve("query-string");
const source = readFileSync(entry, "utf8");
const original = "const decodeComponent = require('decode-uri-component');";
const updated = "const { default: decodeComponent } = require('decode-uri-component');";

if (!source.includes(original)) {
  throw new Error("Unexpected query-string decoder import");
}
writeFileSync(entry, source.replace(original, updated));

const notificationFile = join(dirname(minioEntry), "notification.js");
const notificationSource = readFileSync(notificationFile, "utf8");
const oldImport = 'var _Parser = require("stream-json/jsonl/Parser.js");';
const oldFactory = "const asm = _Parser.make();";

if (!notificationSource.includes(oldImport) || !notificationSource.includes(oldFactory)) {
  throw new Error("Unexpected MinIO notification parser");
}

writeFileSync(
  notificationFile,
  notificationSource
    .replace(oldImport, 'var _Parser = require("stream-json/jsonl/parser.js");')
    .replace(oldFactory, "const asm = _Parser.parser.asStream();"),
);
