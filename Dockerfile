FROM evoapicloud/evolution-api:v2.3.7

# Apply security updates within the inherited Alpine release.
RUN apk upgrade --no-cache

# The startup script uses npm. Upgrade the inherited CLI and its bundled dependencies.
RUN npm install --global --ignore-scripts --no-audit --no-fund npm@11.21.3 \
    && test "$(npm --version)" = "11.21.3"

# Evolution API v2.3.7 ships with an older Baileys runtime. Patch only the
# Baileys runtime dependency while keeping Evolution itself on the stable 2.3.7
# line and preserving the same API contracts used by Athoo backend OTP delivery.
# Important: npm publishes this RC as 7.0.0-rc13, not 7.0.0-rc.13.
# Scope security overrides to the verified parent dependency paths.
RUN npm pkg set 'overrides.@aws-sdk/xml-builder.fast-xml-parser=5.12.1' 'overrides.minio.fast-xml-parser=4.5.7' 'overrides.express.proxy-addr=2.0.8'
# Production starts the compiled dist entrypoint. Keep tsup as build tooling
# so its esbuild binaries and optional tsx dependencies are pruned.
RUN npm pkg set 'devDependencies.tsup=^8.3.5' && npm pkg delete dependencies.tsup
RUN npm install --save-exact --ignore-scripts baileys@7.0.0-rc13 \
    && npm prune --omit=dev --ignore-scripts \
    && node -e "const p=require('./node_modules/baileys/package.json'); if (p.version !== '7.0.0-rc13') { throw new Error('Unexpected Baileys version: ' + p.version) }"

# Do not print the database connection string (which can contain credentials).
RUN grep -Fq 'echo "Database URL: $DATABASE_URL"' Docker/scripts/deploy_database.sh \
    && sed -i '/^[[:space:]]*echo "Database URL: \$DATABASE_URL"[[:space:]]*$/d' Docker/scripts/deploy_database.sh \
    && ! grep -Fq 'echo "Database URL: $DATABASE_URL"' Docker/scripts/deploy_database.sh

EXPOSE 8080
