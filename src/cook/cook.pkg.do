#!/bin/sh
set -eu

# Build package cook, which installs cook and its manual page under
# /usr/local, so it can go on any FreeBSD host:
#
#	pkg add ./cook.pkg
#
# Its version is the time it was built, so each build is an upgrade.
# redo rebuilds it only when cook or its manual page changes.

name="cook"
version=$(date -u +%Y.%m.%d.%H%M%S)

# Each line: mode, source, and path in the package.
files="
0555 cook /usr/local/bin/cook
0444 cook.1 /usr/local/share/man/man1/cook.1
"

redo-ifchange $(echo "${files}" | awk 'NF { print $2 }')

stagedir=$(mktemp -d)
metadir=$(mktemp -d)
trap "rm -rf ${stagedir} ${metadir}" EXIT

# The plist sets each file's owner and mode, so they install owned by
# root, whoever builds the package.
echo '@owner root' > ${metadir}/pkg-plist
echo '@group wheel' >> ${metadir}/pkg-plist
echo "${files}" | while read -r mode src dst; do
	[ -n "${src}" ] || continue
	mkdir -p "${stagedir}$(dirname ${dst})"
	install -m ${mode} ${src} "${stagedir}${dst}"
	printf '@mode %s\n%s\n' ${mode} ${dst} >> ${metadir}/pkg-plist
done

cat > ${metadir}/+MANIFEST <<EOM
name: ${name}
version: "${version}"
origin: local/${name}
comment: "Rebuild the next, seen, and hold merge branches of a git repo"
maintainer: pat@patmaddox.com
prefix: /
www: https://git.sr.ht/~patmaddox/lab/tree/trunk/item/src/${name}
desc: <<EOD
cook rebuilds the next, seen, and hold merge branches from the topics
listed in next's description, the way git.git runs its own. See cook(1).
EOD
deps: {
  git: { origin: "devel/git", version: "0" }
}
EOM

pkg create -m ${metadir} -p ${metadir}/pkg-plist -r ${stagedir} -o ${metadir}
mv ${metadir}/${name}-${version}.pkg ${3}
