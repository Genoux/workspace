MIGRATIONS_DONE="$DOTFILES_STATE/migrations"

# Filenames start with a fixed-width unix timestamp, so glob order is run order.
pending_migrations() {
    local migration
    shopt -s nullglob
    for migration in "$DOTFILES_PATH"/migrations/*.sh; do
        [[ -e $MIGRATIONS_DONE/$(basename "$migration") ]] || printf '%s\n' "$migration"
    done
    shopt -u nullglob
}
