package com.capitulo0.backend;

import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.core.io.ClassPathResource;
import org.springframework.jdbc.datasource.init.ScriptUtils;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.assertThat;

class UserBlockMigrationTests {
    @Test void v19EnforcesDirectionalUniquenessAndForeignKeys() throws Exception {
        try (var connection = DriverManager.getConnection(
                "jdbc:h2:mem:" + UUID.randomUUID() + ";MODE=PostgreSQL", "sa", "");
             var sql = connection.createStatement()) {
            sql.execute("create table users (id bigint primary key)");
            sql.execute("insert into users values (1), (2)");
            ScriptUtils.executeSqlScript(connection,
                    new ClassPathResource("db/migration/V19__create_user_blocks.sql"));
            sql.executeUpdate("insert into user_blocks (blocker_user_id, blocked_user_id) values (1, 2), (2, 1)");
            assertThatThrownBy(() -> sql.executeUpdate(
                    "insert into user_blocks (blocker_user_id, blocked_user_id) values (1, 2)"))
                    .isInstanceOf(SQLException.class);
            assertThatThrownBy(() -> sql.executeUpdate(
                    "insert into user_blocks (blocker_user_id, blocked_user_id) values (1, 1)"))
                    .isInstanceOf(SQLException.class);
            assertThatThrownBy(() -> sql.executeUpdate(
                    "insert into user_blocks (blocker_user_id, blocked_user_id) values (2, 3)"))
                    .isInstanceOf(SQLException.class);
            try (var rows = sql.executeQuery("select count(*) from user_blocks where created_at is not null")) {
                assertThat(rows.next()).isTrue();
                assertThat(rows.getInt(1)).isEqualTo(2);
            }
        }
    }
}
