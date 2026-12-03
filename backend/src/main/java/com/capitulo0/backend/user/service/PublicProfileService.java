
package com.capitulo0.backend.user.service;

import com.capitulo0.backend.auth.service.CurrentUserService;
import com.capitulo0.backend.block.UserBlockPolicy;
import com.capitulo0.backend.common.exception.ApiException;
import com.capitulo0.backend.follow.entity.UserFollow.Status;
import com.capitulo0.backend.follow.repository.UserFollowRepository;
import com.capitulo0.backend.library.repository.LibraryEntryRepository;
import com.capitulo0.backend.user.dto.PublicProfileResponse;
import com.capitulo0.backend.user.entity.User;
import com.capitulo0.backend.user.repository.UserRepository;
import com.capitulo0.backend.verification.entity.VerificationStatus;
import com.capitulo0.backend.verification.repository.OrganizerVerificationRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class PublicProfileService {
    private final UserBlockPolicy blocks;

    private final CurrentUserService current;
    private final UserRepository users;
    private final LibraryEntryRepository library;
    private final UserFollowRepository follows;
    private final ProfileAccessPolicy accessPolicy;
    private final OrganizerVerificationRepository verifications;

    public PublicProfileService(
            CurrentUserService current,
            UserRepository users,
            LibraryEntryRepository library,
            UserFollowRepository follows,
            ProfileAccessPolicy accessPolicy,
            OrganizerVerificationRepository verifications,
            UserBlockPolicy blocks
    ) {
        this.current = current;
        this.users = users;
        this.library = library;
        this.follows = follows;
        this.accessPolicy = accessPolicy;
        this.verifications = verifications;
        this.blocks = blocks;
    }

    @Transactional(readOnly = true)
    public PublicProfileResponse findByUsername(String username) {
        String viewerUid = current.requireIdentity().uid();

        User owner = users.findByUsername(username)
                .orElseThrow(() -> ApiException.notFound("Usuario"));

        Long viewerId = users.findByFirebaseUid(viewerUid).map(User::getId).orElse(null);
        if (viewerId != null && blocks.hasBlockBetween(viewerId, owner.getId())) {
            if (!blocks.blockedByViewer(viewerId, owner.getId())) {
                throw ApiException.notFound("Usuario");
            }
            return new PublicProfileResponse(owner.getId(), owner.getDisplayName(), owner.getUsername(),
                    null, owner.getAvatarUrl(), null, false, false, null, null, null, false, null, true);
        }

        boolean canViewContent = accessPolicy.canViewContent(owner, viewerUid);

        Long followersCount = null;
        Long followingCount = null;
        Long booksCount = null;

        if (canViewContent) {
            followersCount = follows.countVisibleFollowers(owner.getId(), Status.ACCEPTED, viewerId);

            followingCount = follows.countVisibleFollowing(owner.getId(), Status.ACCEPTED, viewerId);

            booksCount = library.countByUserId(owner.getId());
        }

        boolean verifiedOrganizer = verifications.existsByUserIdAndStatus(
                owner.getId(),
                VerificationStatus.APPROVED
        );

        return new PublicProfileResponse(
                owner.getId(),
                owner.getDisplayName(),
                owner.getUsername(),
                owner.getBiography(),
                owner.getAvatarUrl(),
                owner.getCreatedAt(),
                owner.getIsPrivate(),
                canViewContent,
                followersCount,
                followingCount,
                booksCount,
                verifiedOrganizer,
                canViewContent ? com.capitulo0.backend.user.dto.ReadingMoodResponse.from(owner) : null,
                false
        );
    }
}
