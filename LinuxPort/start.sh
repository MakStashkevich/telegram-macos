set -eu
until docker image inspect swift:6.2-noble >/dev/null 2>&1;do sleep 3;done
docker run -d --name loom-linux-check --shm-size=1g -v "$PWD/app:/src:ro" -v "$PWD/log:/log" -v "$PWD/setup.sh:/setup.sh:ro" -w /src swift:6.2-noble sleep infinity
docker exec loom-linux-check bash /setup.sh > log/setup 2>&1
