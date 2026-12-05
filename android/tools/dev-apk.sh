#!/usr/bin/env bash
# Local, opt-in artifact handling. Never signs or installs the production package.
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
artifact_root="$repo_root/build/journal-graph-android"
keystore="${PIRU_DEV_KEYSTORE:-${XDG_DATA_HOME:-$HOME/.local/share}/piru-dev/signing.p12}"
package_id=glass.kagerou.piru.dev
alias_name=piru-dev

usage() {
    echo "Usage: $0 init-key | download RUN_ID | sign UNSIGNED_APK | verify APK | install APK" >&2
    exit 2
}

find_tool() {
    local name=$1 candidate
    if [[ -n ${ANDROID_BUILD_TOOLS:-} && -x $ANDROID_BUILD_TOOLS/$name ]]; then
        printf '%s\n' "$ANDROID_BUILD_TOOLS/$name"
    elif command -v "$name" >/dev/null 2>&1; then
        command -v "$name"
    else
        local sdk=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}
        [[ -n $sdk && -d $sdk/build-tools ]] || { echo "Set ANDROID_BUILD_TOOLS or ANDROID_HOME to an Android SDK containing $name" >&2; exit 1; }
        candidate=$(find "$sdk/build-tools" -mindepth 2 -maxdepth 2 -type f -name "$name" | sort -V | tail -1)
        [[ -n $candidate && -x $candidate ]] || { echo "Android build tool $name not found" >&2; exit 1; }
        printf '%s\n' "$candidate"
    fi
}

check_id() {
    local apk=$1 aapt id
    aapt=$(find_tool aapt)
    id=$("$aapt" dump badging "$apk" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
    [[ $id == "$package_id" ]] || { echo "Refusing APK: expected $package_id, found ${id:-unknown}" >&2; exit 1; }
    echo "Application ID: $id"
}

verify() {
    local apk=$1 signer align
    [[ -f $apk ]] || { echo "APK not found: $apk" >&2; exit 1; }
    check_id "$apk"
    signer=$(find_tool apksigner)
    align=$(find_tool zipalign)
    "$align" -c -P 16 4 "$apk"
    "$signer" verify --verbose --print-certs "$apk"
}

case ${1:-} in
    init-key)
        [[ $# == 1 ]] || usage
        [[ ! -e $keystore ]] || { echo "Keystore already exists: $keystore" >&2; exit 1; }
        umask 077
        mkdir -p "$(dirname "$keystore")"
        keytool -genkeypair -keystore "$keystore" -storetype PKCS12 -alias "$alias_name" \
            -keyalg RSA -keysize 4096 -validity 10000 -dname 'CN=Piru Dev'
        echo "Keep a secure backup of $keystore and its password; future updates require the same key."
        ;;
    download)
        [[ $# == 2 && $2 =~ ^[0-9]+$ ]] || usage
        mkdir -p "$artifact_root/$2"
        gh run download "$2" --repo ayanamixxx/piru --name Piru-arm64-apk --dir "$artifact_root/$2"
        echo "Artifacts: $artifact_root/$2"
        ;;
    sign)
        [[ $# == 2 ]] || usage
        [[ -f $2 && -f $keystore ]] || { echo "Unsigned APK or development keystore missing; run init-key first." >&2; exit 1; }
        check_id "$2"
        align=$(find_tool zipalign)
        signer=$(find_tool apksigner)
        mkdir -p "$artifact_root/signed"
        temp_dir=$(mktemp -d "$artifact_root/signed/.sign.XXXXXXXX")
        trap 'rm -rf "$temp_dir"' EXIT
        "$align" -P 16 -f 4 "$2" "$temp_dir/aligned.apk"
        "$signer" sign --ks "$keystore" --ks-type PKCS12 --ks-key-alias "$alias_name" \
            --v1-signing-enabled false --v2-signing-enabled true --v3-signing-enabled true \
            --out "$temp_dir/Piru-Dev.apk" "$temp_dir/aligned.apk"
        verify "$temp_dir/Piru-Dev.apk"
        mv "$temp_dir/Piru-Dev.apk" "$artifact_root/signed/Piru-Dev.apk"
        echo "Signed APK: $artifact_root/signed/Piru-Dev.apk"
        ;;
    verify)
        [[ $# == 2 ]] || usage
        verify "$2"
        ;;
    install)
        [[ $# == 2 ]] || usage
        verify "$2"
        adb install -r "$2"
        ;;
    *) usage ;;
esac
