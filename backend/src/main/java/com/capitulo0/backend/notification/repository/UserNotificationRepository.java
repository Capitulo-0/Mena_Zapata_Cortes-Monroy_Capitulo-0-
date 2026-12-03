package com.capitulo0.backend.notification.repository;

import com.capitulo0.backend.notification.entity.NotificationType;
import com.capitulo0.backend.notification.entity.UserNotification;
import java.util.Optional;
import java.util.List;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

/**
 * Persistence operations for the in-app notification inbox.
 *
 * All inbox reads must be scoped to the authenticated recipient's user ID,
 * obtained in the service from CurrentUserService.require().getId().
 */
@Repository
public interface UserNotificationRepository extends JpaRepository<UserNotification, Long> {

    @Query("select n from UserNotification n where n.recipientId = :owner and (n.type not in :types or not exists (select 1 from UserBlock b where (b.blockerId = :owner and b.blockedId = n.actorId) or (b.blockerId = n.actorId and b.blockedId = :owner))) order by n.occurredAt desc, n.id desc")
    Page<UserNotification> visibleInbox(Long owner, List<NotificationType> types, Pageable pageable);

    @Query("select count(n) from UserNotification n where n.recipientId = :owner and (n.type not in :types or not exists (select 1 from UserBlock b where (b.blockerId = :owner and b.blockedId = n.actorId) or (b.blockerId = n.actorId and b.blockedId = :owner))) and n.readAt is null")
    long countVisibleUnread(Long owner, List<NotificationType> types);

    Page<UserNotification> findByRecipientIdOrderByOccurredAtDescIdDesc(
            Long recipientId,
            Pageable pageable
    );

    long countByRecipientIdAndReadAtIsNull(Long recipientId);

    Optional<UserNotification> findByIdAndRecipientId(Long id, Long recipientId);

    Optional<UserNotification> findFirstByFollowIdAndType(
            Long followId,
            NotificationType type
    );
}
