package com.capitulo0.backend.follow.repository;

import com.capitulo0.backend.follow.entity.UserFollow;
import com.capitulo0.backend.follow.entity.UserFollow.Status;
import java.util.Optional;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

public interface UserFollowRepository extends JpaRepository<UserFollow, Long> {

    @Query("select f from UserFollow f where f.followingId = :owner and f.status = :status and not exists (select 1 from UserBlock b where (b.blockerId = :owner and b.blockedId = f.followerId) or (b.blockerId = f.followerId and b.blockedId = :owner)) and not exists (select 1 from UserBlock b where (b.blockerId = :viewer and b.blockedId = f.followerId) or (b.blockerId = f.followerId and b.blockedId = :viewer)) order by f.acceptedAt desc, f.id desc")
    Page<UserFollow> visibleFollowers(Long owner, Status status, Long viewer, Pageable pageable);

    @Query("select count(f) from UserFollow f where f.followingId = :owner and f.status = :status and not exists (select 1 from UserBlock b where (b.blockerId = :owner and b.blockedId = f.followerId) or (b.blockerId = f.followerId and b.blockedId = :owner)) and not exists (select 1 from UserBlock b where (b.blockerId = :viewer and b.blockedId = f.followerId) or (b.blockerId = f.followerId and b.blockedId = :viewer))")
    long countVisibleFollowers(Long owner, Status status, Long viewer);

    @Query("select f from UserFollow f where f.followerId = :owner and f.status = :status and not exists (select 1 from UserBlock b where (b.blockerId = :owner and b.blockedId = f.followingId) or (b.blockerId = f.followingId and b.blockedId = :owner)) and not exists (select 1 from UserBlock b where (b.blockerId = :viewer and b.blockedId = f.followingId) or (b.blockerId = f.followingId and b.blockedId = :viewer)) order by f.acceptedAt desc, f.id desc")
    Page<UserFollow> visibleFollowing(Long owner, Status status, Long viewer, Pageable pageable);

    @Query("select count(f) from UserFollow f where f.followerId = :owner and f.status = :status and not exists (select 1 from UserBlock b where (b.blockerId = :owner and b.blockedId = f.followingId) or (b.blockerId = f.followingId and b.blockedId = :owner)) and not exists (select 1 from UserBlock b where (b.blockerId = :viewer and b.blockedId = f.followingId) or (b.blockerId = f.followingId and b.blockedId = :viewer))")
    long countVisibleFollowing(Long owner, Status status, Long viewer);

    Optional<UserFollow> findByFollowerIdAndFollowingId(Long followerId, Long followingId);

    Optional<UserFollow> findByIdAndFollowingId(Long id, Long followingId);

    Page<UserFollow> findByFollowingIdAndStatusOrderByCreatedAtDescIdDesc(
            Long followingId, Status status, Pageable pageable);

    Page<UserFollow> findByFollowingIdAndStatusOrderByAcceptedAtDescIdDesc(
            Long followingId, Status status, Pageable pageable);

    Page<UserFollow> findByFollowerIdAndStatusOrderByAcceptedAtDescIdDesc(
            Long followerId, Status status, Pageable pageable);

    long countByFollowingIdAndStatus(Long followingId, Status status);

    long countByFollowerIdAndStatus(Long followerId, Status status);
}
