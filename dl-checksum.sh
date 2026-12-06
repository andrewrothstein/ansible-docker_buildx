#!/usr/bin/env sh
set -e
DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT
MIRROR=https://github.com/docker/buildx/releases/download

# dl <app> <checksums file> <ver> <os> <arch> [dotexe] [optional]
# an "optional" platform is skipped (with a note on stderr) when upstream's
# checksums.txt does not list it; every other platform must be present
dl()
{
    app=$1
    lchecksums=$2
    ver=$3
    os=$4
    arch=$5
    dotexe=${6:-}
    optional=${7:-}
    platform="${os}-${arch}"
    exe="${app}-v${ver}.${platform}${dotexe}"

    # https://github.com/docker/buildx/releases/download/v0.12.0/buildx-v0.12.0.linux-arm64
    url="${MIRROR}/v${ver}/${exe}"

    sum=$(awk -v e="$exe" '$2 == e || $2 == "*" e {print $1}' "$lchecksums")
    if [ -z "$sum" ] && [ -n "$optional" ]; then
        echo "skipping ${exe}: not listed in ${MIRROR}/v${ver}/checksums.txt" >&2
        return 0
    fi
    if ! printf '%s' "$sum" | grep -Eq '^[0-9a-f]{64}$'; then
        echo "no valid sha256 for ${exe} in ${MIRROR}/v${ver}/checksums.txt" >&2
        exit 1
    fi

    printf "    # %s\n" "$url"
    printf "    %s: sha256:%s\n" "$platform" "$sum"
}

dl_ver() {
    app=$1
    ver=$2
    lchecksums="${DIR}/${app}-${ver}-checksums.txt"
    # https://github.com/docker/buildx/releases/download/v0.12.0/checksums.txt
    curl -fsSL --proto '=https' --tlsv1.2 -o "$lchecksums" "${MIRROR}/v${ver}/checksums.txt"
    printf "  '%s':\n" "$ver"

# unfortunately not in the checksum file! #shakefists
#    dl $app $lchecksums $ver darwin arm64
#    dl $app $lchecksums $ver darwin amd64
    dl "$app" "$lchecksums" "$ver" linux amd64
    dl "$app" "$lchecksums" "$ver" linux arm-v6
    dl "$app" "$lchecksums" "$ver" linux arm-v7
    dl "$app" "$lchecksums" "$ver" linux arm64
    dl "$app" "$lchecksums" "$ver" linux ppc64le
    dl "$app" "$lchecksums" "$ver" linux riscv64
    dl "$app" "$lchecksums" "$ver" linux s390x
    # windows binaries left the checksum file in later releases
    dl "$app" "$lchecksums" "$ver" windows amd64 .exe optional
    dl "$app" "$lchecksums" "$ver" windows arm64 .exe optional
}

for v in "${@:-0.39.1}"; do
    dl_ver buildx "$v"
done
