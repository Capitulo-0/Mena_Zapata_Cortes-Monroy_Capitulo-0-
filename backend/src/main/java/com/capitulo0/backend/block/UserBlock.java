package com.capitulo0.backend.block;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "user_blocks", uniqueConstraints = @UniqueConstraint(
        columnNames = {"blocker_user_id", "blocked_user_id"}))
public class UserBlock {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "blocker_user_id", nullable = false)
    private Long blockerId;
    @Column(name = "blocked_user_id", nullable = false)
    private Long blockedId;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public Long getBlockedId() { return blockedId; }
    public Instant getCreatedAt() { return createdAt; }
}
