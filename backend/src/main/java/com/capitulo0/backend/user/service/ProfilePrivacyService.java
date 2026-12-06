package com.capitulo0.backend.user.service;

import com.capitulo0.backend.auth.service.CurrentUserService;
import com.capitulo0.backend.common.exception.ApiException;
import com.capitulo0.backend.user.dto.UpdatePrivacyRequest;
import com.capitulo0.backend.user.dto.UserResponse;
import com.capitulo0.backend.user.entity.User;
import com.capitulo0.backend.user.mapper.UserMapper;
import com.capitulo0.backend.user.repository.UserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ProfilePrivacyService {

    private final CurrentUserService current;
    private final UserRepository users;

    public ProfilePrivacyService(
        CurrentUserService current,
        UserRepository users
    ) {
        this.current = current;
        this.users = users;
    }

    @Transactional
    public UserResponse update(UpdatePrivacyRequest request) {
        String firebaseUid = current.requireIdentity().uid();

        User user = users.findByFirebaseUid(firebaseUid)
            .orElseThrow(() -> ApiException.notFound("Usuario"));
        user.setIsPrivate(request.isPrivate());

        return UserMapper.toResponse(users.saveAndFlush(user));
    }
}
