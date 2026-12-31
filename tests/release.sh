#!/bin/bash
# Run the actual workflow shell blocks against fixtures and a fake GitHub CLI.
set -euo pipefail
cd "$(dirname "$0")/.."
export RUNNER_TEMP="$(mktemp -d)"
ruby -ryaml -e '
  jobs = YAML.load_file(".github/workflows/release.yml").fetch("jobs")
  File.write(ARGV[0]+"/validate", jobs.fetch("build").fetch("steps").first.fetch("run"))
  File.write(ARGV[0]+"/draft", jobs.fetch("draft").fetch("steps").last.fetch("run"))
' "$RUNNER_TEMP"
cd "$RUNNER_TEMP"
unset GH_TOKEN GITHUB_TOKEN
export GITHUB_REF_NAME=v0.1.0-rc.1 GITHUB_SHA=1234 GITHUB_REPOSITORY=example/direct
for tag in v0.1.0 v2.12.33 v0.1.0-rc.1 v1.2.3-beta.2; do
    GITHUB_REF_NAME=$tag bash -e validate
done
for tag in 'v1.2.3;bad' v1.x.2 v01.1.0 v1.1.1/other v1.2 1.0.0; do
    if GITHUB_REF_NAME=$tag bash -e validate; then exit 1; fi
done
cat > gh <<'MOCK'
#!/bin/bash
set -eu
case "$1" in
    api)
        case "$2" in
            repos/example/direct/git/ref/tags/*)
                case "$SCENARIO" in
                    moved) echo 'commit abcd' ;;
                    annotated) echo 'tag 5678' ;;
                    *) echo "commit $GITHUB_SHA" ;;
                esac ;;
            repos/example/direct/git/tags/5678) echo "commit $GITHUB_SHA" ;;
            *) exit 1 ;;
        esac ;;
    release)
        printf '%s\n' "$@" > "$RUNNER_TEMP/call"
        [[ "$2" == create && "$3" == "$GITHUB_REF_NAME" && "$6" == --verify-tag && "$7" == --draft ]] || exit 1 ;;
    *) exit 1 ;;
esac
MOCK
chmod +x gh
export PATH="$RUNNER_TEMP:$PATH"
if ! command -v sha256sum >/dev/null; then
    printf '%s\n' '#!/bin/sh' 'exec shasum -a 256 "$@"' > sha256sum
    chmod +x sha256sum
fi
mkdir assets
prefix=Bloodbound-Direct-$GITHUB_REF_NAME
for name in macOS-arm64.zip Windows-x64-experimental.zip Windows-arm64-experimental.zip Linux-arm64-experimental.tar.gz Linux-x64-experimental.tar.gz; do
    echo fixture > "assets/$prefix-$name"
done
echo private > assets/unrelated.txt
for SCENARIO in annotated lightweight moved missing; do
    export SCENARIO
    if [[ "$SCENARIO" == missing ]]; then mv "assets/$prefix-macOS-arm64.zip" absent; fi
    if bash draft > "$SCENARIO.log" 2>&1; then
        [[ "$SCENARIO" == annotated || "$SCENARIO" == lightweight ]] || exit 1
        test "$(grep -c '^Bloodbound-Direct-v' call)" = 5
        grep -qx SHA256SUMS call
        if grep -q unrelated call; then exit 1; fi
        mv call "$SCENARIO.call"
    else
        [[ "$SCENARIO" == missing || "$SCENARIO" == moved ]] || exit 1
        test ! -e call
    fi
done
echo "Draft-only release, asset selection and tag safety checks passed"
