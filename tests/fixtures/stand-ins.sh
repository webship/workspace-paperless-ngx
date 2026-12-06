# Stand-ins for the commands the Paperless-ngx plugin's functions run, for its tests: ddev, docker and the core's
# helpers, each call written to $LOG. Nothing here reaches a container or the network.
#   FAIL   start: the project does not start;  shell: the app's shell fails

trim_project_name() { :; }
drop_database() { echo "drop_database" >> "${LOG}" ; }
ddev_up() { ddev "$@" ; }
export_project_db() { echo "export_project_db $*" >> "${LOG}" ; }

# The app's shell: its input written to $LOG.input, and the answer of the plugin's script ("made <name>" or
# "removed <name>", from the input's first two lines).
shell_answer() { local in n r ; in="$(cat)" ; printf '%s' "${in}" > "${LOG}.input" ; n="$(sed -n 1p <<< "${in}")" ; r="$(sed -n 2p <<< "${in}")" ; [ "${FAIL:-}" = shell ] && { echo boom ; return 1 ; } ; if [ "$r" = remove ] ; then echo "removed $n" ; else echo "made $n" ; fi ; }
ddev() {
  echo "ddev $*" >> "${LOG}" ;
  [ "$1" = start ] && [ "${FAIL:-}" = start ] && return 1 ;
  [ "$1" = exec ] && { shell_answer ; return $? ; } ;
  return 0 ;
}
docker() { echo "docker $*" >> "${LOG}" ; case "$1" in exec) shell_answer ;; esac ; }
rt_memory() { echo "rt_memory $*" >> "${LOG}" ; }
rt_service() { echo "rt_service $*" >> "${LOG}" ; }
