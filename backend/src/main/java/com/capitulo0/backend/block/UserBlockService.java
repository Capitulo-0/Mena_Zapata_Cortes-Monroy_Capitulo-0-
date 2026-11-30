package com.capitulo0.backend.block;

import com.capitulo0.backend.auth.service.CurrentUserService;
import com.capitulo0.backend.common.exception.ApiException;
import com.capitulo0.backend.user.entity.User;
import com.capitulo0.backend.user.repository.UserRepository;
import java.time.Instant;
import java.util.List;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class UserBlockService {
    private final CurrentUserService current;
    private final UserRepository users;
    private final UserBlockRepository blocks;
    private final UserBlockPolicy policy;

    public UserBlockService(CurrentUserService current, UserRepository users, UserBlockRepository blocks,
                            UserBlockPolicy policy) {
        this.current = current;
        this.users = users;
        this.blocks = blocks;
        this.policy = policy;
    }

    public record BlockedUser(Long id, String username, String displayName, String avatarUrl, Instant createdAt) {}

    @Transactional(readOnly = true)
    public List<BlockedUser> list() {
        var entries = blocks.findByBlockerIdOrderByCreatedAtDescIdDesc(current.require().getId());
        var targets = users.findAllById(entries.stream().map(UserBlock::getBlockedId).toList())
                .stream().collect(Collectors.toMap(User::getId, Function.identity()));
        return entries.stream().map(entry -> {
            var user = targets.get(entry.getBlockedId());
            return new BlockedUser(user.getId(), user.getUsername(), user.getDisplayName(),
                    user.getAvatarUrl(), entry.getCreatedAt());
        }).toList();
    }

    @Transactional
    public void block(Long target) {
        Long owner = current.require().getId();
        if (owner.equals(target)) throw ApiException.invalid("No puedes bloquearte a ti mismo");
        if (!users.existsById(target)) throw ApiException.notFound("Usuario");
        policy.lockPair(owner, target);
        blocks.insertIfMissing(owner, target);
    }

    @Transactional
    public void unblock(Long target) {
        Long owner = current.require().getId();
        policy.lockPair(owner, target);
        blocks.deleteByBlockerIdAndBlockedId(owner, target);
    }
}
