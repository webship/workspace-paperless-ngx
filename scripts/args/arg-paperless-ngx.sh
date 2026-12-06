#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, and its project on the container runtime.')
parser.add_argument('--runtime',
                    dest='RUNTIME',
                    default="_none_",
                    choices=['ddev', 'docker', 'podman', 'kubernetes'],
                    help='The container runtime to build on: ddev (the default, or container.runtime of settings.yml), docker (Docker Compose), podman or kubernetes.')
parser.add_argument('--database',
                    dest='DATABASE',
                    default="sqlite",
                    choices=['sqlite', 'postgresql'],
                    help="The database: sqlite (the default: the app's own file in the project's folder, no database container) or postgresql (the project's PostgreSQL 17, which the core backs up and the PostgreSQL plugin's DATABASE menu works on).")
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help="Start Paperless-ngx (its first start runs its migrations), wait for its sign-in page and make its admin.")
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open its address in a browser when it is ready.')
ARGEOF
