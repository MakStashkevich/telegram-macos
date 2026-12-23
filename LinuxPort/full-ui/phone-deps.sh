#!/bin/bash
set -euo pipefail
cd /build/ui-phone-deps
for package in libphonenumber-dev libphonenumber8 libabsl20220623t64 libprotobuf32t64 libprotobuf-dev libabsl-dev; do
    file=("${package}"_*.deb)
    test "${#file[@]}" = 1
    digest=$(apt-cache show "$package" | awk '/^SHA256:/ && !seen++ {print $2}')
    printf '%s  %s\n' "$digest" "${file[0]}" | sha256sum --check
done
