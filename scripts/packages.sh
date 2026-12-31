# Blood requires a package cache outside Git checkouts. Keep it separate
# from temporary compiler caches used by build and verification scripts.
case "$(uname)" in
    MINGW*|MSYS*|CYGWIN*)
        BLOOD_PKG_CACHE=$(cygpath -am "${BLOOD_PKG_CACHE:-${LOCALAPPDATA:-$HOME/.cache}/Bloodbound/packages}")
        ;;
    *) BLOOD_PKG_CACHE=${BLOOD_PKG_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/bloodbound/packages} ;;
esac
export BLOOD_PKG_CACHE BLOOD_TOOLCHAIN_AUTO=0
