package com.capitulo0.backend.notification.dto;

import com.capitulo0.backend.notification.entity.NotificationType;
import java.time.Instant;

public record NotificationResponse(
        Long id,
        NotificationType type,
        Long actorId,
        String actorUsername,
        String actorDisplayName,
        String actorAvatarUrl,
        Long followId,
        Instant createdAt,
        Instant occurredAt,
        Instant readAt
) {
}
