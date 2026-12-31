#!/usr/bin/env bash
# Synchronizes or verifies shared plugin assets from src/ to Antigravity, Claude code, and Codex targets.
# Usage:
#   ./scripts/sync.sh          # Sync src/ -> all 3 tool directories
#   ./scripts/sync.sh --check  # Verify all 3 tool directories match src/ and share the same manifest version

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

SRC_ROOT="${REPO_ROOT}/src"
SRC_SKILLS="${SRC_ROOT}/skills"
SRC_RULES="${SRC_ROOT}/rules/AGENTS.md"
SRC_LOGO="${SRC_ROOT}/assets/logo.png"

CHECK_MODE=false
if [[ "${1:-}" == "--check" ]]; then
  CHECK_MODE=true
elif [[ -n "${1:-}" ]]; then
  echo "Usage: $0 [--check]" >&2
  exit 2
fi

TARGET_NAMES=("Antigravity" "Claude code" "Codex")
TARGET_SKILLS=(
  "${REPO_ROOT}/Antigravity/br-automation-st/skills"
  "${REPO_ROOT}/Claude code/br-automation-st/skills"
  "${REPO_ROOT}/Codex/br-automation-st/skills"
)
TARGET_RULES=(
  "${REPO_ROOT}/Antigravity/br-automation-st/rules/AGENTS.md"
  "${REPO_ROOT}/Claude code/br-automation-st/CLAUDE.md"
  "${REPO_ROOT}/Codex/br-automation-st/AGENTS.md"
)
TARGET_LOGOS=(
  "${REPO_ROOT}/Antigravity/br-automation-st/assets/logo.png"
  ""
  "${REPO_ROOT}/Codex/br-automation-st/assets/logo.png"
)
TARGET_MANIFESTS=(
  "${REPO_ROOT}/Antigravity/br-automation-st/plugin.json"
  "${REPO_ROOT}/Claude code/br-automation-st/.claude-plugin/plugin.json"
  "${REPO_ROOT}/Codex/br-automation-st/.codex-plugin/plugin.json"
)

if [[ ! -d "${SRC_ROOT}" ]]; then
  echo "Source directory not found: ${SRC_ROOT}" >&2
  exit 1
fi

extract_version() {
  local manifest="$1"
  sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "${manifest}" | head -n 1
}

if [[ "${CHECK_MODE}" == "true" ]]; then
  errors=()

  for i in "${!TARGET_NAMES[@]}"; do
    name="${TARGET_NAMES[$i]}"
    dst_skills="${TARGET_SKILLS[$i]}"
    dst_rules="${TARGET_RULES[$i]}"
    dst_logo="${TARGET_LOGOS[$i]}"

    # Check rules
    if [[ ! -f "${dst_rules}" ]]; then
      errors+=("MISSING: ${name} rules (${dst_rules})")
    elif ! cmp -s "${SRC_RULES}" "${dst_rules}"; then
      errors+=("DIFF:    ${name} rules ($(basename "${dst_rules}"))")
    fi

    # Check logo
    if [[ -n "${dst_logo}" ]]; then
      if [[ ! -f "${dst_logo}" ]]; then
        errors+=("MISSING: ${name} logo (assets/logo.png)")
      elif ! cmp -s "${SRC_LOGO}" "${dst_logo}"; then
        errors+=("DIFF:    ${name} logo (assets/logo.png)")
      fi
    fi

    # Check skills files (missing / modified)
    while IFS= read -r -d '' src_file; do
      rel="${src_file#${SRC_SKILLS}/}"
      dst_file="${dst_skills}/${rel}"
      if [[ ! -f "${dst_file}" ]]; then
        errors+=("MISSING: ${name} skills/${rel}")
      elif ! cmp -s "${src_file}" "${dst_file}"; then
        errors+=("DIFF:    ${name} skills/${rel}")
      fi
    done < <(find "${SRC_SKILLS}" -type f -print0 | sort -z)

    # Check extra files in target skills
    if [[ -d "${dst_skills}" ]]; then
      while IFS= read -r -d '' dst_file; do
        rel="${dst_file#${dst_skills}/}"
        if [[ ! -f "${SRC_SKILLS}/${rel}" ]]; then
          errors+=("EXTRA:   ${name} skills/${rel} (not in src/skills)")
        fi
      done < <(find "${dst_skills}" -type f -print0 | sort -z)
    fi
  done

  # Check manifest versions match
  expected_version=""
  version_summary=()
  version_mismatch=false
  for i in "${!TARGET_NAMES[@]}"; do
    name="${TARGET_NAMES[$i]}"
    manifest="${TARGET_MANIFESTS[$i]}"
    if [[ ! -f "${manifest}" ]]; then
      errors+=("MISSING: ${name} manifest (${manifest})")
    else
      ver="$(extract_version "${manifest}")"
      version_summary+=("${name}=${ver}")
      if [[ -z "${expected_version}" ]]; then
        expected_version="${ver}"
      elif [[ "${ver}" != "${expected_version}" ]]; then
        version_mismatch=true
      fi
    fi
  done

  if [[ "${version_mismatch}" == "true" ]]; then
    errors+=("VERSION MISMATCH across plugin.json manifests: ${version_summary[*]}")
  fi

  if (( ${#errors[@]} > 0 )); then
    echo "Sync verification FAILED (${#errors[@]} issue(s)):" >&2
    for err in "${errors[@]}"; do
      echo "  - ${err}" >&2
    done
    echo "Run './scripts/sync.sh' to synchronize targets from src/." >&2
    exit 1
  fi

  echo "Sync verification PASSED: All 3 targets match src/ (version ${expected_version})."
  exit 0
fi

# Sync mode
for i in "${!TARGET_NAMES[@]}"; do
  name="${TARGET_NAMES[$i]}"
  dst_skills="${TARGET_SKILLS[$i]}"
  dst_rules="${TARGET_RULES[$i]}"
  dst_logo="${TARGET_LOGOS[$i]}"

  mkdir -p "$(dirname "${dst_rules}")"
  cp -f "${SRC_RULES}" "${dst_rules}"

  if [[ -n "${dst_logo}" ]]; then
    mkdir -p "$(dirname "${dst_logo}")"
    cp -f "${SRC_LOGO}" "${dst_logo}"
  fi

  rm -rf "${dst_skills}"
  mkdir -p "${dst_skills}"
  cp -R "${SRC_SKILLS}/." "${dst_skills}/"

  echo "Synced: ${name}"
done

echo "Sync complete. Run './scripts/sync.sh --check' to verify."
