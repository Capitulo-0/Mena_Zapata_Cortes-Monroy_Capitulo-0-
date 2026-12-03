package com.capitulo0.backend.block;

import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/me/blocks")
public class UserBlockController {
    private final UserBlockService service;

    public UserBlockController(UserBlockService service) { this.service = service; }

    @GetMapping
    public List<UserBlockService.BlockedUser> list() { return service.list(); }

    @PostMapping("/{targetUserId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void block(@PathVariable Long targetUserId) { service.block(targetUserId); }

    @DeleteMapping("/{targetUserId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void unblock(@PathVariable Long targetUserId) { service.unblock(targetUserId); }
}
