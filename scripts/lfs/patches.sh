# shellcheck shell=bash
# shellcheck disable=SC2154 # project_root is initialized by the caller through paths.sh.
# Validate the entire series before modifying the extracted source.
apply_package_patches() {
    local package=$1 source_dir=$2 directory name change
    directory="$project_root/patches/$package"
    [[ -d "$directory" ]] || return 0

    if [[ ! -f "$directory/series" ]]; then
        echo "Missing patch series: $directory/series" >&2
        return 1
    fi

    local -a ordered=()
    local -A listed=()
    while IFS= read -r name || [[ -n "$name" ]]; do
        [[ -n "$name" && "$name" != \#* ]] || continue
        if [[ ! "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._+-]*\.patch$ ]]; then
            echo "Invalid patch name in $directory/series: $name" >&2
            return 1
        fi
        if [[ -v "listed[$name]" ]]; then
            echo "Duplicate patch in $directory/series: $name" >&2
            return 1
        fi
        if [[ ! -f "$directory/$name" ]]; then
            echo "Missing patch: $directory/$name" >&2
            return 1
        fi
        listed[$name]=1
        ordered+=("$directory/$name")
    done < "$directory/series"

    for change in "$directory/"*.patch; do
        [[ -e "$change" || -L "$change" ]] || continue
        name=${change##*/}
        if [[ ! -v "listed[$name]" ]]; then
            echo "Unlisted patch in $directory/series: $name" >&2
            return 1
        fi
    done

    for change in "${ordered[@]}"; do
        patch --batch -d "$source_dir" -p1 < "$change" || return 1
    done
}
