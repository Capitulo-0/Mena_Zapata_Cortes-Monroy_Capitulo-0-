package com.capitulo0.backend;

import com.capitulo0.backend.auth.model.AuthenticatedFirebaseUser;
import com.capitulo0.backend.auth.service.FirebaseTokenVerifier;
import com.capitulo0.backend.catalog.book.entity.Book;
import com.capitulo0.backend.catalog.book.repository.BookRepository;
import com.capitulo0.backend.user.entity.User;
import com.capitulo0.backend.user.repository.UserRepository;
import java.net.URI;
import java.net.http.*;
import java.util.*;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=create-drop",
        "spring.datasource.url=jdbc:h2:mem:user-block-endpoints;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE"
})
@ActiveProfiles("test")
class UserBlockEndpointTests {
    private static final String BLOCKS = "/api/me/blocks";

    @Value("${local.server.port}") int port;
    @MockitoBean FirebaseTokenVerifier verifier;
    @Autowired UserRepository users;
    @Autowired BookRepository books;
    @Autowired JdbcTemplate jdbc;
    private final HttpClient http = HttpClient.newHttpClient();
    private final JsonMapper json = JsonMapper.builder().build();

    @BeforeAll
    static void createJdbcOnlyFavoritesTable(@Autowired JdbcTemplate jdbc) {
        // This table is managed by SQL in production and has no Hibernate entity.
        jdbc.execute("""
            create table user_book_favorites (
                user_id bigint not null references users(id),
                book_id bigint not null references books(id),
                created_at timestamp with time zone not null default current_timestamp,
                primary key (user_id, book_id)
            )
            """);
    }

    record Account(Long id, String username, String token) {}

    Account account(boolean isPrivate) {
        var key = UUID.randomUUID().toString().replace("-", "");
        var user = User.create();
        user.setUsername("u_" + key.substring(0, 20));
        user.setEmail(key + "@example.test");
        user.setFirebaseUid(key);
        user.setIsPrivate(isPrivate);
        user.setDisplayName("Lector de prueba");
        user.setBiography("Biografía reservada");
        users.saveAndFlush(user);
        return session(user);
    }

    Account session(User user) {
        String token = "fixture-" + UUID.randomUUID();
        when(verifier.verify(token)).thenReturn(
                new AuthenticatedFirebaseUser(user.getFirebaseUid(), user.getEmail(), "Lector", true));
        return new Account(user.getId(), user.getUsername(), token);
    }

    JsonNode call(String method, String path, Account account, String body, int status) throws Exception {
        var request = HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port + path))
                .header("Content-Type", "application/json")
                .method(method, body == null ? HttpRequest.BodyPublishers.noBody()
                        : HttpRequest.BodyPublishers.ofString(body));
        if (account != null) request.header("Authorization", "Bearer " + account.token);
        var response = http.send(request.build(), HttpResponse.BodyHandlers.ofString());
        assertThat(response.statusCode()).as("%s %s: %s", method, path, response.body()).isEqualTo(status);
        return response.body().isBlank() ? null : json.readTree(response.body());
    }

    JsonNode get(String path, Account account, int status) throws Exception {
        return call("GET", path, account, null, status);
    }

    String profile(Account account) { return "/api/users/" + account.username; }
    String follow(Account account) { return "/api/follows/" + account.username; }

    @Test void directedOwnershipIdempotencyAndNewFirebaseToken() throws Exception {
        var a = account(false);
        var b = account(false);
        var c = account(false);
        get(BLOCKS, null, 401);
        call("POST", BLOCKS + "/" + b.id, null, null, 401);
        call("DELETE", BLOCKS + "/" + b.id, null, null, 401);
        call("POST", BLOCKS + "/" + a.id, a, null, 400);
        call("POST", BLOCKS + "/9223372036854775807", a, null, 404);
        call("POST", BLOCKS + "/" + b.id, a, "{\"blocker_user_id\":" + c.id + "}", 204);
        var saved = get(BLOCKS, a, 200);
        assertThat(saved.size()).isEqualTo(1);
        assertThat(saved.get(0).get("id").asLong()).isEqualTo(b.id);
        assertThat(saved.get(0).get("username").asText()).isEqualTo(b.username);
        assertThat(saved.get(0).get("createdAt").asText()).isNotBlank();
        call("POST", BLOCKS + "/" + b.id, a, null, 204);
        var newSession = session(users.findById(a.id).orElseThrow());
        assertThat(get(BLOCKS, newSession, 200)).isEqualTo(saved);
        assertThat(get(BLOCKS, b, 200).size()).isZero();
        assertThat(get(BLOCKS, c, 200).size()).isZero();
        call("DELETE", BLOCKS + "/" + a.id, b, null, 204);
        get(profile(a), b, 404);
        assertThat(get(profile(b), a, 200).get("blockedByMe").asBoolean()).isTrue();
        call("POST", BLOCKS + "/" + a.id, b, null, 204);
        assertThat(get(profile(a), b, 200).get("blockedByMe").asBoolean()).isTrue();
        call("DELETE", BLOCKS + "/" + b.id, a, null, 204);
        call("DELETE", BLOCKS + "/" + b.id, a, null, 204);
        get(profile(b), a, 404);
        call("DELETE", BLOCKS + "/" + a.id, b, null, 204);
        get(profile(b), a, 200);
    }

    @Test void blockOverridesAcceptedAndPendingFollowsAndFiltersSocialNotifications() throws Exception {
        var a = account(true);
        var b = account(true);
        long accepted = call("POST", follow(a), b, null, 201).get("id").asLong();
        call("PATCH", "/api/follows/requests/" + accepted + "/accept", a, null, 200);
        long pending = call("POST", follow(b), a, null, 201).get("id").asLong();
        get(profile(a) + "/activity", b, 200);
        jdbc.update("insert into user_notifications (recipient_id, actor_id, type, created_at, occurred_at) values (?, ?, 'ORGANIZER_APPROVED', current_timestamp, current_timestamp)", b.id, a.id);
        var inboxBefore = get("/api/notifications", b, 200).get("content");
        long requestId = 0;
        for (var row : inboxBefore) {
            if ("FOLLOW_REQUEST".equals(row.get("type").asText())) requestId = row.get("id").asLong();
        }
        assertThat(requestId).isPositive();
        call("POST", BLOCKS + "/" + b.id, a, null, 204);
        get(profile(a) + "/activity", b, 403);
        get(profile(b) + "/activity", a, 403);
        assertThat(get(profile(b), a, 200).get("biography").isNull()).isTrue();
        assertThat(get("/api/users/search?q=" + a.username, b, 200).size()).isZero();
        call("POST", follow(a), b, null, 403);
        call("POST", follow(b), a, null, 403);
        call("PATCH", "/api/follows/requests/" + pending + "/accept", b, null, 403);
        assertThat(get(follow(a) + "/status", b, 200).get("status").isNull()).isTrue();
        assertThat(get(follow(a) + "/followers", a, 200).get("content").size()).isZero();
        assertThat(get(follow(a) + "/counts", a, 200).get("followersCount").asInt()).isZero();
        var visible = get("/api/notifications", b, 200).get("content");
        assertThat(visible.size()).isEqualTo(1);
        assertThat(visible.get(0).get("type").asText()).isEqualTo("ORGANIZER_APPROVED");
        assertThat(get("/api/notifications/unread-count", b, 200).get("count").asInt()).isEqualTo(1);
        call("PATCH", "/api/notifications/" + requestId + "/read", b, null, 404);
        var c = account(false);
        call("POST", BLOCKS + "/" + c.id, a, null, 204);
        call("POST", follow(c), a, null, 403);
        call("POST", follow(a), c, null, 403);
        call("DELETE", BLOCKS + "/" + b.id, a, null, 204);
        get(profile(a) + "/activity", b, 200);
        assertThat(get(follow(b) + "/status", a, 200).get("status").asText()).isEqualTo("PENDING");
        assertThat(get("/api/notifications", b, 200).get("content")).isEqualTo(inboxBefore);
    }

    @Test void hidesHistoricalStoriesCommentsAndReviewsWithoutDeletingThem() throws Exception {
        var a = account(false);
        var b = account(false);
        var c = account(false);
        var book = Book.create();
        book.setTitle("Libro compartido");
        long bookId = books.saveAndFlush(book).getId();
        String bookPath = "/api/books/" + bookId;
        String comments = bookPath + "/comments";
        long commentId = call("POST", comments, b, "{\"content\":\"Comentario previo\",\"anonymous\":true}", 201).get("id").asLong();
        call("POST", comments, c, "{\"content\":\"Respuesta previa\",\"anonymous\":false,\"parentId\":" + commentId + "}", 201);
        jdbc.update("insert into book_reviews (book_id,user_id,rating,review_text,visibility,created_at,updated_at) values (?,?,5,'Reseña previa','PUBLIC',current_timestamp,current_timestamp)", bookId, b.id);
        String story = UUID.randomUUID().toString();
        String writerPath = "/api/me/writer/stories/" + story;
        String publicPath = "/api/writer/stories/" + story;
        String chapterPath = publicPath + "/chapters/chapter-1/comments";
        String stamp = "2026-11-17T03:00:00Z";
        var chapter = Map.of("id", "chapter-1", "title", "Capítulo", "content", "Texto para publicación",
                "order", 1, "isPublished", false, "createdAt", stamp, "updatedAt", stamp);
        var draft = Map.of("id", story, "title", "Historia histórica", "synopsis", "Sinopsis de prueba",
                "genre", "Cuento", "status", "draft", "chapters", List.of(chapter),
                "revision", 0, "createdAt", stamp, "updatedAt", stamp);
        var created = call("POST", writerPath, b, json.writeValueAsString(draft), 200);
        call("POST", writerPath + "/publication", b,
                "{\"published\":true,\"revision\":" + created.get("revision").asLong() + "}", 200);
        jdbc.update("insert into saved_community_stories (user_id,story_key) values (?,?)", a.id, story);
        jdbc.update("insert into story_reviews (story_key,user_id,rating,review_text,visibility,created_at,updated_at) values (?,?,4,'Historia reseñada','PUBLIC',current_timestamp,current_timestamp)", story, a.id);
        call("POST", chapterPath, a, "{\"content\":\"Capítulo comentado\",\"anonymous\":false}", 201);
        assertThat(get("/api/me/library/stories", a, 200).toString()).contains(story);
        call("POST", BLOCKS + "/" + b.id, a, null, 204);
        assertThat(get("/api/writer/stories", a, 200).toString()).doesNotContain(story);
        assertThat(get("/api/me/library/stories", a, 200).toString()).doesNotContain(story);
        get(publicPath, a, 404);
        get(publicPath, c, 200);
        get(chapterPath, a, 404);
        assertThat(get(chapterPath, b, 200).size()).isZero();
        assertThat(get(publicPath + "/reviews", b, 200).size()).isZero();
        call("PUT", publicPath + "/reviews/mine", a, "{\"rating\":5,\"visibility\":\"PUBLIC\"}", 404);
        call("POST", "/api/me/library/stories/" + story, a, null, 404);
        assertThat(get(comments, a, 200).size()).isZero();
        assertThat(get(comments, c, 200).size()).isEqualTo(2);
        assertThat(get(bookPath + "/reviews", a, 200).size()).isZero();
        assertThat(get(bookPath + "/reviews/summary", a, 200).get("ratingCount").asInt()).isZero();
        call("POST", comments + "/" + commentId + "/likes", a, null, 404);
        call("POST", comments, a, "{\"content\":\"Respuesta directa\",\"anonymous\":false,\"parentId\":" + commentId + "}", 404);
        call("DELETE", BLOCKS + "/" + b.id, a, null, 204);
        assertThat(get(comments, a, 200).size()).isEqualTo(2);
        assertThat(get(bookPath + "/reviews", a, 200).size()).isEqualTo(1);
        assertThat(get(chapterPath, b, 200).size()).isEqualTo(1);
        assertThat(get(publicPath + "/reviews", b, 200).size()).isEqualTo(1);
        assertThat(get("/api/me/library/stories", a, 200).toString()).contains(story);
    }
}
