FROM evoapicloud/evolution-api:v2.3.7

# Apply security updates within the inherited Alpine release.
RUN apk upgrade --no-cache

# The startup script uses npm. Upgrade the inherited CLI and its bundled dependencies.
RUN npm install --global --ignore-scripts --no-audit --no-fund npm@11.21.3 \
    && test "$(npm --version)" = "11.21.3"

# Evolution API v2.3.7 ships with an older Baileys runtime. Patch only the
# Baileys runtime dependency while keeping Evolution itself on the stable 2.3.7
# line and preserving the same API contracts used by Athoo backend OTP delivery.
# Scope security overrides to the verified parent dependency paths.
RUN npm pkg set 'overrides.@aws-sdk/xml-builder.fast-xml-parser=5.12.1' 'overrides.minio.fast-xml-parser=5.12.1' 'overrides.express.proxy-addr=2.0.8'
# Production starts the compiled dist entrypoint. Keep tsup as build tooling
# so its esbuild binaries and optional tsx dependencies are pruned.
RUN npm pkg set 'devDependencies.tsup=^8.3.5' && npm pkg delete dependencies.tsup
# Keep the HTTP server and clients on their existing major versions.
RUN npm pkg set 'dependencies.axios=1.20.0' 'dependencies.compression=1.8.2' \
    'dependencies.multer=2.5.0' 'dependencies.undici=7.30.1' \
    'overrides.express.body-parser=1.20.9' 'overrides.express.path-to-regexp=0.1.13' \
    'overrides.express.qs=6.16.1' 'overrides.body-parser.qs=6.16.1'
# Limit overrides to the same dependency lines used by Chatwoot and Socket.IO.
RUN npm pkg set 'overrides.@figuro/chatwoot-sdk.axios=0.34.0' \
    'overrides[engine.io@^6]=6.6.13' 'overrides[socket.io-parser@^4]=4.2.7' \
    'overrides[ws@^8]=8.23.0' 'overrides[ip-address@^10]=10.7.4'
# Update the affected dependency lines and the supported libvips consumer.
RUN npm pkg set 'dependencies.sharp=0.35.5' 'dependencies.uuid=13.0.1' 'dependencies.form-data=4.0.6' \
    'overrides[brace-expansion@^2]=2.1.7' 'overrides[minimatch@^9]=9.0.7' \
    'overrides[lodash@^4]=4.18.1' 'overrides[jws@^3]=3.2.3' \
    'overrides[defu@^6]=6.1.5' 'overrides[effect@^3]=3.22.1'
# MinIO 8.0.7 uses the patched parser's major version upstream.
RUN npm pkg set 'dependencies.minio=8.0.7' 'dependencies.@sentry/node=10.78.1'
RUN npm pkg set 'overrides[deepmerge-ts@^7]=8.0.2'
RUN npm pkg set 'overrides[query-string@^7].decode-uri-component=0.5.1' \
    'overrides[css-what@^6]=8.1.0' 'overrides.node-cron.uuid=11.1.1'
RUN npm pkg set 'dependencies.i18next=26.3.4' 'overrides.minio.stream-json=3.9.0'
# Jimp 1.7 supports patched Zod and satisfies Baileys' Jimp peer. Scope the SDK's optional Zod peer override
# to OpenAI v4 so the existing Assistants request signatures stay intact.
RUN npm pkg set 'dependencies.jimp=1.7.0' 'dependencies.link-preview-js=4.0.4' \
    'overrides.openai.zod=4.6.7'
RUN npm install --save-exact --ignore-scripts baileys@7.2.2 \
    && npm prune --omit=dev --ignore-scripts \
    && node -e "const p=require('./node_modules/baileys/package.json'); if (p.version !== '7.2.2') { throw new Error('Unexpected Baileys version: ' + p.version) }"

# Do not print the database connection string (which can contain credentials).
RUN grep -Fq 'echo "Database URL: $DATABASE_URL"' Docker/scripts/deploy_database.sh \
    && sed -i '/^[[:space:]]*echo "Database URL: \$DATABASE_URL"[[:space:]]*$/d' Docker/scripts/deploy_database.sh \
    && ! grep -Fq 'echo "Database URL: $DATABASE_URL"' Docker/scripts/deploy_database.sh

# Adapt MinIO's dependencies to their patched file and stream APIs.
COPY Docker/scripts/athoo-minio-compat.cjs Docker/scripts/athoo-minio-compat.cjs
RUN node Docker/scripts/athoo-minio-compat.cjs

# Preserve the upstream provider mapping while running the already installed
# Prisma CLI directly. npm is needed during image build only.
COPY --chmod=755 Docker/scripts/athoo-prisma.sh Docker/scripts/athoo-prisma.sh
RUN grep -Fq 'npm run db:deploy' Docker/scripts/deploy_database.sh \
    && grep -Fq 'npm run db:generate' Docker/scripts/deploy_database.sh \
    && sed -i 's|npm run db:deploy|./Docker/scripts/athoo-prisma.sh deploy|; s|npm run db:generate|./Docker/scripts/athoo-prisma.sh generate|' Docker/scripts/deploy_database.sh \
    && test -x node_modules/.bin/prisma \
    && global_npm="$(npm root -g)/npm" \
    && test -f "$global_npm/package.json" \
    && rm -rf "$global_npm" \
    && rm -f /usr/local/bin/npm /usr/local/bin/npx

EXPOSE 8080
ENTRYPOINT ["/bin/bash", "-c", ". ./Docker/scripts/deploy_database.sh && exec node dist/main"]
