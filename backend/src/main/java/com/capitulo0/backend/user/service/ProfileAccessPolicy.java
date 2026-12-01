package com.capitulo0.backend.user.service;

import com.capitulo0.backend.follow.entity.UserFollow.Status;
import com.capitulo0.backend.follow.repository.UserFollowRepository;
import com.capitulo0.backend.user.entity.User;
import com.capitulo0.backend.user.repository.UserRepository;
import org.springframework.stereotype.Component;
import com.capitulo0.backend.block.UserBlockPolicy;

@Component
public class ProfileAccessPolicy {

    private final UserRepository users;
    private final UserBlockPolicy blocks;
    private final UserFollowRepository follows;

    public ProfileAccessPolicy(UserRepository users, UserFollowRepository follows, UserBlockPolicy blocks) {
        this.users = users;
        this.follows = follows;
        this.blocks = blocks;
    }

    public boolean canViewContent(User profileOwner, String viewerFirebaseUid) {
        var viewer = viewerFirebaseUid == null || viewerFirebaseUid.isBlank()
                ? java.util.Optional.<User>empty() : users.findByFirebaseUid(viewerFirebaseUid);
        if (viewer.map(user -> blocks.hasBlockBetween(user.getId(), profileOwner.getId())).orElse(false)) {
            return false;
        }
        // Los perfiles públicos son visibles para cualquier visitante autenticado.
        if (!Boolean.TRUE.equals(profileOwner.getIsPrivate())) {
            return true;
        }

        if (viewerFirebaseUid == null || viewerFirebaseUid.isBlank()) {
            return false;
        }

        // El propietario conserva siempre acceso a su contenido.
        if (viewerFirebaseUid.equals(profileOwner.getFirebaseUid())) {
            return true;
        }

        // Las solicitudes pendientes NO conceden acceso al perfil privado.
        return viewer.flatMap(account -> follows.findByFollowerIdAndFollowingId(
                        account.getId(), profileOwner.getId()))
                .map(relationship -> relationship.getStatus() == Status.ACCEPTED)
                .orElse(false);
    }
}
