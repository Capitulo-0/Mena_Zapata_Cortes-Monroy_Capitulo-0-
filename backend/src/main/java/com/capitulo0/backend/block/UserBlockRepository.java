package com.capitulo0.backend.block;

import java.util.List;
import java.util.Set;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;

public interface UserBlockRepository extends JpaRepository<UserBlock, Long> {
    List<UserBlock> findByBlockerIdOrderByCreatedAtDescIdDesc(Long blockerId);
    boolean existsByBlockerIdAndBlockedId(Long blockerId, Long blockedId);
    boolean existsByBlockerIdAndBlockedIdOrBlockerIdAndBlockedId(
            Long first, Long second, Long reverseFirst, Long reverseSecond);

    @Query("""
        select case when b.blockerId = :userId then b.blockedId else b.blockerId end
        from UserBlock b where b.blockerId = :userId or b.blockedId = :userId
        """)
    Set<Long> counterparts(@Param("userId") Long userId);

    @Modifying
    @Query(value = """
        insert into user_blocks (blocker_user_id, blocked_user_id, created_at)
        values (:owner, :target, current_timestamp) on conflict do nothing
        """, nativeQuery = true)
    int insertIfMissing(@Param("owner") Long owner, @Param("target") Long target);

    void deleteByBlockerIdAndBlockedId(Long blockerId, Long blockedId);
}
