#!/bin/bash

# Genoux/offhand 3d6b45f packages a udev rule missing from its 0.8.1
# archive. Keep the checkout clean for the next pull and invalidate old
# builds once. Later upstream commits use their own recipe unchanged.
prepare_custom_recipe() {
    local repository=$1 checkout=$2 staging=$3
    recipe_dir=$checkout
    recipe_revision=$(git -C "$recipe_dir" rev-parse HEAD) || return 1
    if [[ $repository == Genoux/offhand && $recipe_revision == 3d6b45fb29215574b4c7ea44fe973695aa11b01b ]]; then
        recipe_dir=$staging
        mkdir -p "$recipe_dir" || return 1
        git -C "$checkout" show HEAD:offhand.install >"$recipe_dir/offhand.install" || return 1
        git -C "$checkout" show HEAD:PKGBUILD | sed \
            -e 's/^pkgver=0\.8\.1$/pkgver=0.9.1/' \
            -e 's/a9bc82316f1fae8893ae3de3c1adc79670f59536215b7ffc9a66d205000fcee2/6c3d6de55c5c52c3fcbb9cd99f6a32a2568b596227c5ee7d0a853682e7e6c39f/' \
            >"$recipe_dir/PKGBUILD" || return 1
        recipe_revision+=" offhand-0.9.1"
    fi
}
