set -euo pipefail

[[ $(uname -s) == Linux ]] || exit 0

prefix=$(brew --prefix)
shim=$(realpath "$(dirname "$0")/gcc-shim")
target="$prefix/bin/gcc"

# Ignore our own link when checking for unversioned compilers.
for compiler in "$prefix/bin"/{gcc,clang} /usr/bin/{gcc,clang}; do
    [[ -f "$compiler" && -x "$compiler" && ! "$compiler" -ef "$shim" ]] || continue
    if [[ -L "$target" && "$target" -ef "$shim" ]]; then
        rm -v -- "$target"
    fi
    exit 0
done

# Homebrew checks for a compiler even for precompiled, unbottled formulae.
if [[ -L "$target" && "$target" -ef "$shim" ]]; then
    exit 0
fi
ln -svT -- "$shim" "$target"
