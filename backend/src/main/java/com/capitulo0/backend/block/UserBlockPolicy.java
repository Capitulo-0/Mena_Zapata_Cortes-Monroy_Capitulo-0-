package com.capitulo0.backend.block;

import com.capitulo0.backend.common.exception.ApiException;
import com.capitulo0.backend.user.repository.UserRepository;
import java.util.Set;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

@Component
public class UserBlockPolicy {
    private final UserBlockRepository blocks;
    private final UserRepository users;

    public UserBlockPolicy(UserBlockRepository blocks, UserRepository users) {
        this.blocks = blocks;
        this.users = users;
    }

    // Called inside write transactions to serialize block and follow mutations.
    public void lockPair(Long first, Long second) {
        users.lockPair(first, second);
    }

    public boolean hasBlockBetween(Long first, Long second) {
        return !first.equals(second)
                && blocks.existsByBlockerIdAndBlockedIdOrBlockerIdAndBlockedId(first, second, second, first);
    }

    public boolean blockedByViewer(Long viewer, Long target) {
        return blocks.existsByBlockerIdAndBlockedId(viewer, target);
    }

    public Set<Long> counterparts(Long viewer) {
        return blocks.counterparts(viewer);
    }

    public void requireInteraction(Long actor, Long target) {
        if (hasBlockBetween(actor, target)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "Interacción no disponible");
        }
    }

}
