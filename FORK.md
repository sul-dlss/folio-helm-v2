# sul-dlss fork of folio-helm-v2

This fork publishes FOLIO module charts for SUL's Eureka deployments ([folio-eureka](https://github.com/sul-dlss/folio-eureka)).
The upstream README describes the charts. This file covers how the fork differs from upstream and how to maintain it.

## Branches and publishing

- `gh-pages` is the working branch. Charts are both developed and published from it: every push runs
  `.github/workflows/package.yaml` (chart-releaser), which publishes any chart version not yet in `index.yaml`.
  A change without a version bump is never published.
- Changes go in as PRs to `gh-pages`. Upstream changes come in by merging `folio-org/folio-helm-v2` `master` into a
  branch cut from `gh-pages`.
- Upstream's Jenkins publish pipeline (`Jenkinsfile`, `scripts/index-charts.sh`) isn't used here. Leave it out when
  merging.

## Versions

- Keep our chart versions above both what we've already published and upstream's. If upstream's version of a chart is
  ever higher, take the higher one and bump its patch.
- Our charts depend on folio-common `0.3.x`, not upstream's `~0.2.0`. Keep our dependency ranges when merging.
- A folio-common change needs every chart that depends on it bumped too. Each chart bundles folio-common when
  it's packaged.

## Local changes to keep when merging upstream

- **`MOD_USERS_KEYCLOAK_URL` in the sidecar env** (`charts/folio-common/templates/_sidecar.tpl`). folio-org#240
  removed it, and that removal merges without a conflict, so check for it after every merge. folio-module-sidecar
  reads it until 4.0.5 ([folio-module-sidecar#403](https://github.com/folio-org/folio-module-sidecar/pull/403)).
  Without it, the sidecar uses `http://mod-users-keycloak:8081`, a port our Service doesn't expose. We set it to
  `:8082` in the `eureka-common` secret. Drop it, its unit tests and the secret key once folio-eureka is on
  sidecar 4.0.5 or later. Trillium R1-2026-GA ships 4.0.0.
- **`QUARKUS_HTTP_LIMITS_MAX_BODY_SIZE: "204800k"`** for every module (#20), instead of upstream's
  namespace-specific value.
- **`extra_deploy.yaml`** in edge-ncip, mod-z3950 and platform-complete.

## Native sidecars

folio-common renders a sidecar as a native sidecar (an `initContainers` entry with `restartPolicy: Always`) only when
`sidecarContainers.NAME.native` is true ([folio-org#242](https://github.com/folio-org/folio-helm-v2/pull/242),
default false). folio-eureka sets `sidecarContainers.eureka.native: true` in each namespace's `common/sidecar.yaml`.
Without it, the sidecar quietly goes back to being a regular container.

## CI

`.github/workflows/ci.yaml` runs on every PR to `gh-pages`:

- **helm lint:** `.github/scripts/lint-charts.sh` runs `helm lint --strict` on each changed chart, with
  `eureka.enabled=true` and `sidecarContainers.eureka.native=true`. When folio-common changes, it lints every chart
  that depends on it. Charts in `.github/lint-skip.txt` already fail and aren't deployed, so they're skipped.
- **helm unittest:** the suites in `test/folio-common/tests/` run against `test/folio-common`, a small application
  chart that includes folio-common. It lives outside `charts/`, so it's never published.

To run them locally:

```sh
.github/scripts/lint-charts.sh origin/gh-pages   # or with no argument, for every chart

helm plugin install https://github.com/helm-unittest/helm-unittest.git --version v1.2.1   # once; Helm 4 also needs --verify=false
helm dependency update test/folio-common
helm unittest test/folio-common
```

## Upstream sync checklist

1. Branch from `gh-pages` and run `git merge upstream/master`.
2. Resolve `Chart.yaml` version conflicts as above. Keep our dependency ranges.
3. Check that the local changes above are still there.
4. Bump the versions of the charts the merge changes.
5. Open a PR to `gh-pages` and wait for CI to pass. Then render a few module charts with folio-eureka's values,
   and check that the sidecar is under `initContainers` and `MOD_USERS_KEYCLOAK_URL` is present.
