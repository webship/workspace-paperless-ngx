#!/usr/bin/env bash

# workspace-name: Paperless-ngx (a document archive)

# Installed by the Paperless-ngx plugin (plugins.sh --install paperless-ngx); __WORKSPACE__ is the workspace it was
# installed into.
#
# Run Paperless-ngx 3.5.1 from its official image on GHCR, by digest, with Redis as its task broker and its own SQLite
# database (--database postgresql: the project's PostgreSQL 17 instead). With --install the admin ("admin") is made at
# the first start, its password in .webship-paperless/admin-password (0600). The workspace is container-based (DDEV by
# default, at https://<name>.ddev.site); --runtime docker, podman or kubernetes builds it on Docker Compose, Podman or a
# Kubernetes cluster instead.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="paperless-ngx";
distribution_title="Paperless-ngx";
distribution_webroot="";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} project in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/paperless-ngx/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/paperless-ngx/args/arg-paperless-ngx.sh || exit 1 ;

shift $#;

paperless_ngx_build ;
