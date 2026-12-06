#!/usr/bin/env bash

# Paperless-ngx for the Webship Workspace: run the document manager from its official image on GHCR, by digest, with
# Redis as its task broker, its own SQLite database by default (or the project's PostgreSQL), make its admin, and wire
# the step pack for Paperless-ngx into the testing setup of such a project.
#
# Placed by `plugins.sh --install paperless-ngx` in core/scripts/plugins/paperless-ngx/functions/, where bootstrap
# sources it after the core's own functions. Everything runs in containers:
#   on DDEV        the image as a service of the project's own (.ddev/docker-compose.paperless-ngx.yaml: its web server,
#                  task worker, scheduler and consumer in one container, started by the image's own /init), Redis beside
#                  it, and DDEV's nginx sending the project's address to it (the plugin's own nginx config);
#   elsewhere      the image as the runtime layer's generic stack (its web container: migrations, then the task worker,
#                  scheduler and consumer beside the web server, as the stack's user), Redis as a service of the
#                  project's own (rt_service).
#
# The database: --database sqlite (the default) is the document manager's own SQLite file in the project's folder, and
# the project has no database container (`ddev config --omit-containers=db`); --database postgresql is the project's
# PostgreSQL 17, the core's own (its backup is the core's dump, and the PostgreSQL plugin's DATABASE menu applies).
# The documents, their thumbnails and the index are in the project's folder too (.webship-paperless/), so the row's
# Backup archives them with the folder.
#
# The admin ("admin") is made at the first start by paperless-ngx-admin.py through the app's own Django shell, its
# password read on the input from .webship-paperless/admin-password (0600), never on a command line or in the
# environment. The app's secret is made once, into the same folder.
#
# The project's folder: .webship-paperless/ (0700): paperless.env (0600: the app's settings and secret), admin-password
# (0600), paperless-ngx-admin.py, webship_paperless_settings.py (Secure cookies on https), line, database; data/, media/,
# consume/, export/ (the app's own folders).
#
# A project of this builder is recognised by its mark (.ddev/config.paperless-ngx.yaml on DDEV, `platform:
# paperless-ngx` in compose.yaml elsewhere), and these names are the ones the core's tools look for (the plugin's name
# with _ for -):
#   set_paperless_ngx_users          none by default
#   add_paperless_ngx_users          the user "webship-viewer" (view only), its password in .webship-paperless/
#   cancel_paperless_ngx_users       that user removed
#   testing_configure_paperless_ngx  the step pack in the testing stack                  (cmd-tools-testing.sh <project>)
#   paperless_ngx_is_project

readonly PAPERLESS_NGX_STEPS_PACKAGE='@webship-js/paperless-ngx-steps';
readonly PAPERLESS_NGX_STEPS_VERSION='^2.0.0';

# The release the builder is proven with: the official image on GHCR, by digest. A newer one: put its name and digest
# here (and in the step pack's demo), and run its proofs (README).
readonly PAPERLESS_NGX_LINE='3.5.1';
readonly PAPERLESS_NGX_IMAGE='ghcr.io/paperless-ngx/paperless-ngx@sha256:8508853b8a0f8394074260957d0be186c8c64f346973b24a7583de4580f306b9';   # 3.5.1
readonly PAPERLESS_NGX_REDIS='docker.io/library/redis@sha256:c64b96d6536e15e0ab770ad32fd52e8022ba87cd2c3bcc97c031e50a75176ad3';   # 8.4.9-alpine
readonly PAPERLESS_NGX_POSTGRES='postgres:17';

readonly PAPERLESS_NGX_PORT='8000';
readonly PAPERLESS_NGX_OWN='.webship-paperless';
readonly PAPERLESS_NGX_ADMIN='admin';
readonly PAPERLESS_NGX_VIEWER='webship-viewer';
readonly PAPERLESS_NGX_RUNTIMES='ddev docker podman kubernetes';
# The image's own folders, and where the stack (off DDEV) has the project.
readonly PAPERLESS_NGX_SRC='/usr/src/paperless/src';
readonly PAPERLESS_NGX_IN_CONTAINER='/var/www/html';
# The containers' memory limits, through the core's runtime layer (rt_memory); a person's `memory:` in
# core/config/plugin.paperless-ngx.settings.yml wins. The app touched 1 GB during its first migrations and rests near
# 660 MiB (its web server, task worker, scheduler and consumer, one process each).
readonly PAPERLESS_NGX_MEMORY='1280m';
readonly PAPERLESS_NGX_REDIS_MEMORY='64m';
readonly PAPERLESS_NGX_DB_MEMORY='384m';
readonly PAPERLESS_NGX_MAIL_MEMORY='128m';
readonly PAPERLESS_NGX_DDEV_WEB_MEMORY='512m';

# No default users.
function set_paperless_ngx_users() {
  users=();
}

function paperless_ngx_runtime() {
  if declare -f runtime_of > /dev/null ; then runtime_of ; else echo 'ddev' ; fi
}

function paperless_ngx_url() {
  if declare -f rt_url > /dev/null ; then rt_url ; else echo "https://${PROJECT_NAME}.ddev.site" ; fi
}

function paperless_ngx_is_project() {
  local project_path="$1";
  [ -f "${project_path}/.ddev/config.paperless-ngx.yaml" ] && return 0 ;
  declare -f rt_is_platform > /dev/null && rt_is_platform "${project_path}" paperless-ngx ;
}

function paperless_ngx_plugin_dir() {
  echo "${WORKSPACE_SCRIPTS}/plugins/paperless-ngx" ;
}

# The database a project was built with: sqlite or postgresql (.webship-paperless/database).
function paperless_ngx_database_of() {
  local f="$1/${PAPERLESS_NGX_OWN}/database" ;
  if [ -s "${f}" ] ; then head -1 "${f}" ; else echo sqlite ; fi
}

# The app's settings (0600), read by the image's own start: Redis, its folders, its address (and so its allowed hosts
# and CSRF origins), the scheme DDEV's router or the stack tells it, its secret (made once), one process for each of
# its parts, and the project's PostgreSQL when the project has one.
#   paperless_ngx_write_env <project folder> <address> <runtime> <database>
function paperless_ngx_write_env() {
  local project_path="$1" address="$2" runtime="$3" database="$4" own dirs host ;
  own="${project_path}/${PAPERLESS_NGX_OWN}" ;
  # The app's folders: the image's own on DDEV (the project's folders mounted there), the project's off DDEV.
  dirs='/usr/src/paperless' ; [ "${runtime}" = ddev ] || dirs="${PAPERLESS_NGX_IN_CONTAINER}/${PAPERLESS_NGX_OWN}" ;
  ( umask 077
    [ -s "${own}/app-secret" ] || python3 -c 'import secrets; print(secrets.token_urlsafe(48), end="")' > "${own}/app-secret" ;
    {
      echo "# The settings of the project's Paperless-ngx, written by the Paperless-ngx builder of the workspace; build"
      echo "# again rather than editing by hand."
      echo "PAPERLESS_REDIS=redis://redis:6379"
      echo "PAPERLESS_SECRET_KEY=$(cat "${own}/app-secret")"
      echo "PAPERLESS_URL=${address}"
      # The address's host, and the container's own: the runtime's health probe asks 127.0.0.1 (Kubernetes' readiness).
      host="${address#*://}" ; host="${host%%/*}" ; host="${host%:*}" ;
      echo "PAPERLESS_ALLOWED_HOSTS=${host},127.0.0.1,localhost"
      echo "PAPERLESS_USE_X_FORWARD_HOST=true"
      echo "PAPERLESS_PROXY_SSL_HEADER=[\"HTTP_X_FORWARDED_PROTO\", \"https\"]"
      echo "PAPERLESS_DATA_DIR=${dirs}/data"
      echo "PAPERLESS_MEDIA_ROOT=${dirs}/media"
      echo "PAPERLESS_CONSUMPTION_DIR=${dirs}/consume"
      echo "PAPERLESS_EXPORT_DIR=${dirs}/export"
      echo "PAPERLESS_TIME_ZONE=UTC"
      echo "PAPERLESS_OCR_LANGUAGE=eng"
      echo "PAPERLESS_PORT=${PAPERLESS_NGX_PORT}"
      echo "PAPERLESS_WEBSERVER_WORKERS=1"
      echo "PAPERLESS_TASK_WORKERS=1"
      echo "PAPERLESS_THREADS_PER_WORKER=1"
      echo "PAPERLESS_CONSUMER_POLLING=5"
      echo "PAPERLESS_ENABLE_UPDATE_CHECK=false"
      if [ "${address%%://*}" = https ] ; then
        # Its session and CSRF cookies Secure on https: the app's own settings with Django's two cookie flags
        # (webship_paperless_settings.py), as Paperless-ngx reads no setting of its environment for them.
        local settings_dir='/usr/local/share/webship' ;
        [ "${runtime}" = ddev ] || settings_dir="${PAPERLESS_NGX_IN_CONTAINER}/${PAPERLESS_NGX_OWN}" ;
        echo "PYTHONPATH=${settings_dir}"
        echo "DJANGO_SETTINGS_MODULE=webship_paperless_settings"
      fi
      if [ "${runtime}" = ddev ] ; then
        # The image's /init runs its parts as its own user, mapped to this machine's, who owns the project's folders.
        echo "USERMAP_UID=$(id -u)"
        echo "USERMAP_GID=$(id -g)"
      fi
      if [ "${database}" = postgresql ] ; then
        echo "PAPERLESS_DBENGINE=postgresql"
        echo "PAPERLESS_DBHOST=db"
        echo "PAPERLESS_DBPORT=5432"
        echo "PAPERLESS_DBNAME=db"
        echo "PAPERLESS_DBUSER=db"
        echo "PAPERLESS_DBPASS=db"
      fi
    } > "${own}/paperless.env"
  ) ;
}

# The builder's own files: the admin's password (made once, kept on later builds), the line, the database, the users'
# script, and the app's folders.
function paperless_ngx_write_own() {
  local project_path="$1" database="$2" own from d ;
  own="${project_path}/${PAPERLESS_NGX_OWN}" ; from="$(paperless_ngx_plugin_dir)" ;
  mkdir -p -m 700 "${own}" && chmod 700 "${own}" || return 1 ;
  for d in data media consume export ; do mkdir -p "${own}/${d}" || return 1 ; done
  ( umask 077
    [ -s "${own}/admin-password" ] || python3 -c 'import secrets; print("Ws-" + secrets.token_urlsafe(18), end="")' > "${own}/admin-password" ;
    printf '%s\n' "${PAPERLESS_NGX_LINE}" > "${own}/line" ;
    printf '%s\n' "${database}" > "${own}/database" ;
  ) || return 1 ;
  cp "${from}/paperless-ngx-admin.py" "${from}/webship_paperless_settings.py" "${own}/" || return 1 ;
}

function paperless_ngx_write_ddev_config() {
  local project_path="$1" database="$2" ;
  mkdir -p "${project_path}/.ddev/nginx_full" || return 1 ;
  {
    echo "# Paperless-ngx in this project: its official image as a service of the project's own, Redis beside it, the"
    echo "# project's address sent to it by DDEV's nginx (nginx_full/nginx-site.conf). Written by the Paperless-ngx builder"
    echo "# of the workspace; build again rather than editing by hand."
    echo "services:"
    echo "  paperless:"
    echo "    container_name: ddev-\${DDEV_SITENAME}-paperless"
    echo "    image: ${PAPERLESS_NGX_IMAGE}"
    echo "    restart: \"no\""
    echo "    env_file:"
    echo "      - ../${PAPERLESS_NGX_OWN}/paperless.env"
    echo "    volumes:"
    echo "      - ../${PAPERLESS_NGX_OWN}/data:/usr/src/paperless/data"
    echo "      - ../${PAPERLESS_NGX_OWN}/media:/usr/src/paperless/media"
    echo "      - ../${PAPERLESS_NGX_OWN}/consume:/usr/src/paperless/consume"
    echo "      - ../${PAPERLESS_NGX_OWN}/export:/usr/src/paperless/export"
    echo "      - ../${PAPERLESS_NGX_OWN}/paperless-ngx-admin.py:/usr/local/share/webship/paperless-ngx-admin.py:ro"
    echo "      - ../${PAPERLESS_NGX_OWN}/webship_paperless_settings.py:/usr/local/share/webship/webship_paperless_settings.py:ro"
    echo "    depends_on:"
    echo "      - redis"
    [ "${database}" = postgresql ] && echo "      - db"
    echo "    labels:"
    echo "      com.ddev.site-name: \${DDEV_SITENAME}"
    echo "      com.ddev.approot: \${DDEV_APPROOT}"
    echo "  redis:"
    echo "    container_name: ddev-\${DDEV_SITENAME}-redis"
    echo "    image: ${PAPERLESS_NGX_REDIS}"
    echo "    restart: \"no\""
    echo "    labels:"
    echo "      com.ddev.site-name: \${DDEV_SITENAME}"
    echo "      com.ddev.approot: \${DDEV_APPROOT}"
  } > "${project_path}/.ddev/docker-compose.paperless-ngx.yaml" ;
  {
    echo "# Paperless-ngx in this project (docker-compose.paperless-ngx.yaml). Written by the Paperless-ngx builder of the workspace."
    echo "webimage_extra_packages: []"
  } > "${project_path}/.ddev/config.paperless-ngx.yaml" ;
  cat > "${project_path}/.ddev/nginx_full/nginx-site.conf" <<NGINX
# The project's address sent to Paperless-ngx (the service paperless, port ${PAPERLESS_NGX_PORT}). Written by the
# Paperless-ngx builder of the workspace (not by DDEV: no generated mark, so DDEV keeps it); build again rather than
# editing by hand.
server {
    listen 80 default_server;
    listen 443 ssl default_server;

    ssl_certificate /etc/ssl/certs/master.crt;
    ssl_certificate_key /etc/ssl/certs/master.key;

    include /etc/nginx/monitoring.conf;

    # Documents are uploaded through the address.
    client_max_body_size 100m;
    error_log /dev/stdout info;
    access_log /var/log/nginx/access.log;

    # DDEV's router ends TLS and comes here over plain http: the scheme the app is told is the router's own
    # (X-Forwarded-Proto), else this server's.
    set \$forwarded_proto \$scheme;
    if (\$http_x_forwarded_proto) {
        set \$forwarded_proto \$http_x_forwarded_proto;
    }

    location / {
        proxy_pass http://paperless:${PAPERLESS_NGX_PORT};
        proxy_http_version 1.1;
        # The app's live updates (a document consumed, a task done) come over a WebSocket.
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host \$host;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$forwarded_proto;
        proxy_set_header X-Forwarded-Host \$host;
        proxy_read_timeout 300s;
        proxy_max_temp_file_size 0;
    }

    include /etc/nginx/common.d/*.conf;
    include /mnt/ddev_config/nginx/*.conf;
}
NGINX
}

function paperless_ngx_runtime_config() {
  rt_claim paperless-ngx || return 1 ;
  rt_stack image "${PAPERLESS_NGX_IMAGE}" || return 1 ;
  # The image's own entry point is its /init (s6, which starts its parts as root and maps its user): that is its start
  # on DDEV. On the stack the server line starts the parts itself, as the stack's user, so the entry point is cleared.
  printf '%s\n' "# The image's /init is its start on DDEV; on the stack, serve.sh starts its parts as the stack's user." 'ENTRYPOINT []' \
    | rt_web_build paperless-ngx || return 1 ;
  rt_service redis "${PAPERLESS_NGX_REDIS}" --port 6379 || return 1 ;
  rt_serve "${PAPERLESS_NGX_PORT}" "$(paperless_ngx_serve_line)" ;
}

# The command the web container runs off DDEV, from the project's root in it, as the stack's user: the settings from
# the project's file, the migrations, then the task worker, the scheduler and the consumer beside the web server (what
# the image's /init starts on DDEV), the web server in the foreground.
function paperless_ngx_serve_line() {
  local celery='/usr/local/bin/celery --skip-checks --app paperless' ;
  echo "set -a ; . ./${PAPERLESS_NGX_OWN}/paperless.env ; set +a ; cd ${PAPERLESS_NGX_SRC} && python3 manage.py migrate --skip-checks --no-input && { ${celery} worker --loglevel INFO --without-mingle --without-gossip & ${celery} beat --loglevel INFO --schedule \"\${PAPERLESS_DATA_DIR}/celerybeat-schedule.db\" & python3 manage.py document_consumer --skip-checks & GRANIAN_HOST=0.0.0.0 GRANIAN_PORT=${PAPERLESS_NGX_PORT} GRANIAN_WORKERS=1 exec granian --interface asginl --ws --loop uvloop paperless.asgi:application ; }" ;
}

# The containers' memory limits (rt_memory): the app's (the service paperless on DDEV, the stack's web container
# elsewhere), Redis's, the database's when the project has one and, off DDEV, the stack's mail catcher's.
function paperless_ngx_memory() {
  local runtime="${1:-ddev}" database="${2:-sqlite}" ;
  if [ "${runtime}" = ddev ] ; then
    rt_memory paperless "${PAPERLESS_NGX_MEMORY}" || return 1 ;
    # DDEV's web container: its nginx sending the address to the app, and DDEV's own services.
    rt_memory web "${PAPERLESS_NGX_DDEV_WEB_MEMORY}" || return 1 ;
  else
    rt_memory web "${PAPERLESS_NGX_MEMORY}" || return 1 ;
    rt_memory mail "${PAPERLESS_NGX_MAIL_MEMORY}" || return 1 ;
  fi
  rt_memory redis "${PAPERLESS_NGX_REDIS_MEMORY}" || return 1 ;
  if [ "${database}" = postgresql ] ; then rt_memory db "${PAPERLESS_NGX_DB_MEMORY}" || return 1 ; fi
  return 0 ;
}

# The app's own Django shell in its running container, the code read from the project's copy of the users' script and
# its input from the caller (a user's name, role and password, never on a command line): on DDEV the service paperless,
# as the image's own user; elsewhere the stack's web container, through the runtime layer's `ddev exec`.
#   paperless_ngx_shell <project folder> < input
function paperless_ngx_shell() {
  local project_path="$1" runtime name ; runtime="$(cd "${project_path}" && paperless_ngx_runtime)" ;
  name="$(basename "${project_path}")" ;
  if [ "${runtime}" = ddev ] ; then
    local code="exec(open('/usr/local/share/webship/paperless-ngx-admin.py').read())" ;
    docker exec -i -u paperless -w "${PAPERLESS_NGX_SRC}" "ddev-${name}-paperless" python3 manage.py shell -c "${code}" 2>&1 ;
    return "${PIPESTATUS[0]}" ;
  fi
  ( cd "${project_path}" && ddev exec "set -a ; . ${PAPERLESS_NGX_IN_CONTAINER}/${PAPERLESS_NGX_OWN}/paperless.env ; set +a ; cd ${PAPERLESS_NGX_SRC} && python3 manage.py shell -c \"exec(open('${PAPERLESS_NGX_IN_CONTAINER}/${PAPERLESS_NGX_OWN}/paperless-ngx-admin.py').read())\"" ) 2>&1 ;
}

# Make (or set again) a user, or remove one, through the plugin's script: its name and role (admin, viewer or remove),
# its password read from a file (never on a command line).   paperless_ngx_user <project folder> <name> <role> [<password file>]
function paperless_ngx_user() {
  local project_path="$1" name="$2" role="$3" file="${4:-}" ;
  {
    printf '%s\n%s\n' "${name}" "${role}" ;
    if [ -n "${file}" ] ; then cat "${file}" ; fi ;
    printf '\n' ;
  } | paperless_ngx_shell "${project_path}" | grep -qE "^(made|removed) ${name}$" ;
}

# The app answers its sign-in page, from this machine.
function paperless_ngx_healthy() {
  local project_path="$1" url ;
  url="$(cd "${project_path}" && PROJECT_NAME="$(basename "${project_path}")" paperless_ngx_url)" ;
  [ "$(curl -ks -o /dev/null -w '%{http_code}' --max-time 10 "${url}/accounts/login/")" = 200 ] ;
}

# Wait for the app to answer, up to 10 minutes (its first start runs its migrations).
function paperless_ngx_wait() {
  local project_path="$1" attempt ;
  for attempt in $(seq 1 120) ; do
    paperless_ngx_healthy "${project_path}" && return 0 ;
    sleep 5 ;
  done
  echo "Paperless-ngx does not answer its sign-in page." ;
  return 1 ;
}

function paperless_ngx_build() {
  trim_project_name ;
  local base_url runtime database ;
  runtime="$(paperless_ngx_runtime)" ;
  database="${DATABASE:-sqlite}" ; [ "${database}" = '_none_' ] && database=sqlite ;
  if [ "${RUNTIME:-_none_}" != '_none_' ] && [ "${RUNTIME}" != "${runtime}" ] ; then
    echo "--runtime ${RUNTIME} needs a Webship Workspace with the container runtimes (webship/workspace#694): update the workspace, or build on DDEV." ;
    exit 1 ;
  fi
  case " ${PAPERLESS_NGX_RUNTIMES} " in
    *" ${runtime} "*) ;;
    *) echo "Paperless-ngx builds on DDEV, Docker Compose, Podman and Kubernetes for now (--runtime ddev, docker, podman or kubernetes), not on ${runtime}: that runtime is not proven for it yet. Nothing was changed." ; exit 1 ;;
  esac
  case "${database}" in
    sqlite|postgresql) ;;
    *) echo "--database takes sqlite (the default) or postgresql, not ${database}. Nothing was changed." ; exit 1 ;;
  esac
  if ! declare -F rt_memory > /dev/null || ! declare -F rt_service > /dev/null ; then
    echo "Paperless-ngx's containers are capped and its Redis is a service of the project's own through the core's runtime layer: it needs Webship Workspace 1.0.60 or newer. Update the workspace. Nothing was changed." ;
    exit 1 ;
  fi
  if [ ${#PROJECT_NAME} -gt 40 ] || ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9][a-z0-9-]*$ ]] ; then
    echo "The project name ${PROJECT_NAME} must be small letters, digits and dashes (its address and its containers take it). Nothing was changed." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;
  drop_database ;
  rm -rf "${PROJECT_NAME:?}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  local db_args=(--omit-containers=db) ;
  [ "${database}" = postgresql ] && db_args=(--database="${PAPERLESS_NGX_POSTGRES}") ;
  if [ "${runtime}" == 'ddev' ] ; then
    ddev config --project-type=php --docroot="" "${db_args[@]}" --project-name=${PROJECT_NAME} --auto < /dev/null || exit 1 ;
  else
    ddev config --project-type=generic --webserver-type=generic --docroot="" "${db_args[@]}" --project-name=${PROJECT_NAME} --auto < /dev/null || exit 1 ;
  fi
  paperless_ngx_write_own "${project_path}" "${database}" || { echo "Paperless-ngx's own files could not be written." ; exit 1 ; } ;
  if [ "${runtime}" == 'ddev' ] ; then
    paperless_ngx_write_ddev_config "${project_path}" "${database}" || exit 1 ;
  else
    paperless_ngx_runtime_config || { echo "Paperless-ngx's stack could not be written through the runtime layer." ; exit 1 ; } ;
  fi
  base_url="$(paperless_ngx_url)" ;
  paperless_ngx_write_env "${project_path}" "${base_url}" "${runtime}" "${database}" || { echo "Paperless-ngx's settings could not be written." ; exit 1 ; } ;
  paperless_ngx_memory "${runtime}" "${database}" || { echo "Paperless-ngx's memory limits could not be written through the runtime layer." ; exit 1 ; } ;

  local said_db="its own SQLite database" ; [ "${database}" = postgresql ] && said_db="the project's PostgreSQL 17" ;
  if [ "${INSTALL}" == 'yes' ] ; then
    echo "Starting the project: Paperless-ngx ${PAPERLESS_NGX_LINE} with Redis and ${said_db}${runtime:+ on ${runtime}}; its first start runs its migrations (a few minutes)." ;
    ddev_up start -y < /dev/null || exit 1 ;
    paperless_ngx_wait "${project_path}" || exit 1 ;
    paperless_ngx_user "${project_path}" "${PAPERLESS_NGX_ADMIN}" admin "${project_path}/${PAPERLESS_NGX_OWN}/admin-password" \
      || { echo "Paperless-ngx's admin could not be made." ; exit 1 ; } ;
    echo "${doc_name} ${PROJECT_NAME} is served: Paperless-ngx ${PAPERLESS_NGX_LINE} with ${said_db}." ;
    echo "Go to ${base_url}   (sign in as ${PAPERLESS_NGX_ADMIN}; its password is in ${PAPERLESS_NGX_OWN}/admin-password)" ;
  else
    echo "${doc_name} ${PROJECT_NAME} is ready: Paperless-ngx ${PAPERLESS_NGX_LINE} with ${said_db}, at ${base_url} once started; build with --install to make its admin." ;
  fi
  [ "${LAUNCH}" == 'yes' ] && ddev launch ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}

function add_paperless_ngx_users() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" own ;
  own="${project_path}/${PAPERLESS_NGX_OWN}" ;
  ( umask 077 ; python3 -c 'import secrets; print("Ws-" + secrets.token_urlsafe(15), end="")' > "${own}/webship-viewer-password" ) || return 1 ;
  paperless_ngx_user "${project_path}" "${PAPERLESS_NGX_VIEWER}" viewer "${own}/webship-viewer-password" || { echo "  The user ${PAPERLESS_NGX_VIEWER} could not be made." ; return 1 ; } ;
  echo "  The user ${PAPERLESS_NGX_VIEWER} is made (it may view the documents and their filing, and change nothing); its password is in ${PAPERLESS_NGX_OWN}/webship-viewer-password." ;
}

function cancel_paperless_ngx_users() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;
  paperless_ngx_user "${project_path}" "${PAPERLESS_NGX_VIEWER}" remove \
    || { echo "  The user ${PAPERLESS_NGX_VIEWER} could not be removed." ; return 1 ; } ;
  rm -f "${project_path}/${PAPERLESS_NGX_OWN}/webship-viewer-password" ;
  echo "  The user ${PAPERLESS_NGX_VIEWER} is removed." ;
}

# The user tools take the platform's name as it is typed: the dashboard's Users verbs give paperless_ngx (the core's
# spelling of a plugin's name in a function), a person may type paperless-ngx. Both reach the same functions.
function set_paperless-ngx_users() { set_paperless_ngx_users "$@" ; }
function add_paperless-ngx_users() { add_paperless_ngx_users "$@" ; }
function cancel_paperless-ngx_users() { cancel_paperless_ngx_users "$@" ; }

# ---------------------------------------------------------------------------------------------------------------------
# The step pack in the testing stack
# ---------------------------------------------------------------------------------------------------------------------

# The step pack in the testing stack of a project of this builder: the pack in package.json, its step definitions in
# cucumber.js after webship-js's own, the project's address where the scaffold has its placeholder, and its settings:
# the admin's name and the project's file of its password (read at the run, never written into cucumber.js). Every
# part is skipped when it is already done.
function testing_configure_paperless_ngx() {
  local project_path="$1" address ;
  paperless_ngx_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Paperless-ngx: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi
  address="$(cd "${project_path}" && PROJECT_NAME="${PROJECT_NAME:-$(basename "${project_path}")}" paperless_ngx_url)" ;
  echo "Adding the step pack for Paperless-ngx (${PAPERLESS_NGX_STEPS_PACKAGE} ${PAPERLESS_NGX_STEPS_VERSION}).";
  python3 - "${project_path}" "${PAPERLESS_NGX_STEPS_PACKAGE}" "${PAPERLESS_NGX_STEPS_VERSION}" "${address}" "${PAPERLESS_NGX_OWN}" "${PAPERLESS_NGX_ADMIN}" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, address, own, admin = sys.argv[1:7]

pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    entry = "'node_modules/%s/tests/step-definitions/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + entry + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + entry + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + entry)
    print('  cucumber.js: the step definitions of %s' % pack)

wp = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if wp and not re.search(r"^\s*documentArchive:\s*\{", src, re.M):
    indent = wp.group(1) + '  '
    lines = ["// Paperless-ngx: its admin, and the project's file of the admin's password (read at the run, never written here).",
             "documentArchive: {",
             "  username: %s," % json.dumps(admin),
             "  passwordFile: process.env.PAPERLESS_PASSWORD_FILE || require('path').join(__dirname, '%s/admin-password')," % own,
             "},"]
    src = src[:wp.end()] + '\n' + '\n'.join(indent + l for l in lines) + src[wp.end():]
    print("  cucumber.js: the admin and the file of its password")

placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if address and placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the archive (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF
  local feature="$(paperless_ngx_plugin_dir)/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" && echo "  tests/features/site.feature: a first feature" ;
  fi
}
