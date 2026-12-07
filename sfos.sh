#!/bin/sh
set -eu
cd "$(dirname "$0")"
name=archive

case "$(uname -m)" in
aarch64) goarch=arm64 ;;
x86_64) goarch=amd64 ;;
armv7l) goarch=arm ;;
i686|i386) goarch=386 ;;
*)
	echo "sfos.sh: unsupported machine $(uname -m)" >&2
	exit 1
	;;
esac

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export CGO_ENABLED=1 GOOS=linux GOARCH="$goarch" CC=gcc GOTOOLCHAIN=local
export CGO_CFLAGS="-fPIC"
export GOPROXY="${GOPROXY:-https://proxy.golang.org,direct}"

go build -buildmode=c-archive -o "$work/go.a" .
gcc -c -fPIC -I shim -o "$work/shim.o" shim/shim.c
{
	echo "{"
	echo "  global:"
	awk '{ sub(/^_/, ""); print "    " $0 ";" }' shim/exports.txt
	echo "  local:"
	echo "    *;"
	echo "};"
} >"$work/exports.ver"
mkdir -p sfos-work
gcc -shared -fPIC -o "sfos-work/lib${name}.so" \
	-Wl,-soname,"lib${name}.so" \
	-Wl,--version-script,"$work/exports.ver" \
	"$work/shim.o" \
	-Wl,--whole-archive "$work/go.a" -Wl,--no-whole-archive \
	-lpthread -ldl -lm
echo "built sfos-work/lib${name}.so"
