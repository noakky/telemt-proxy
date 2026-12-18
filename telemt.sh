#!/bin/bash

# dependencies: docker swarm
if [ "${SYSTEM_DEBUG}" == "true" ]; then
  PS4='$(date "+%F %H:%M:%S") (${BASH_SOURCE}:${LINENO}): ${FUNCNAME[0]:+${FUNCNAME[0]}(): }'
  set -x
fi

PRJPATH=${PRJPATH:-$(dirname $0)}
TIMEOUT=${TIMEOUT:-30}
PROJECT=$(echo ${PROJECT:-telemt} | tr '[:upper:]' '[:lower:]')

COMPOSEFILE=${PRJPATH}/docker-compose.yaml
CONFIGFILES="${PRJPATH}/config.toml ${PRJPATH}/web/index.html ${PRJPATH}/traefik/_general.yaml"

for FILE in ${COMPOSEFILE} ${CONFIGFILES}; do
  if [ ! -f "${FILE}" ]; then
    echo "${FILE} not exist"
    exit 1
  fi
done

# swarm configs are immutable, version config names by content hash
export TELEMT_CONFIG_VERSION=$(cat ${CONFIGFILES} | sha256sum | cut -c1-12)

telemtInstall(){
  if ! docker network ls --format '{{.Name}}' | grep -qx traefik-public; then
    docker network create --driver overlay --attachable traefik-public
  fi
  docker compose --file ${COMPOSEFILE} pull
  DATE_SINCE=$(date +%s)
  timeout ${TIMEOUT} docker stack deploy --detach=false -q --compose-file ${COMPOSEFILE} ${PROJECT}
  docker stack ps ${PROJECT} --no-trunc || exit 1
  docker service ls -q -f name=${PROJECT} | xargs -n1 -t docker service logs --since ${DATE_SINCE}
  remove_stack_config ${PROJECT}
}

telemtUninstall(){
  docker stack rm --detach=false ${PROJECT}
  remove_stack_volume ${PROJECT}
}

remove_stack_config(){
  echo "Removing unused Stack Configs $1:"
  for config in $(docker config ls --filter label=com.docker.stack.namespace=$1 --format '{{.Name}}'); do
    case "${config}" in
      *_${TELEMT_CONFIG_VERSION}) ;;
      *) docker config rm ${config} || true ;;
    esac
  done
}

remove_stack_volume(){
  echo "Removing Stack Volumes $1:"
  for volume in $(docker volume ls --filter label=com.docker.stack.namespace=$1 -q); do
    echo "Removing volume ${volume}"
    until docker volume ls -q -f dangling=true | grep -qx ${volume}; do
      echo "...waiting for dangling volume ${volume}"
      sleep 1
    done
    docker volume rm ${volume}
  done
}

if [[ -z "${1}" ]]; then
  echo "Usage: $0 telemtInstall|telemtUninstall"
  exit 1
fi

${1}
