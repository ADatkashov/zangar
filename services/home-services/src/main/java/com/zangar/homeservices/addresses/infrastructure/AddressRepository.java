package com.zangar.homeservices.addresses.infrastructure;

import com.zangar.homeservices.addresses.application.AddressModels.AddressInput;
import com.zangar.homeservices.addresses.application.AddressModels.AddressView;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Saved addresses; every statement is scoped to the owner or checked against it by the caller. */
@Repository
public class AddressRepository {
    private final JdbcClient jdbc;

    AddressRepository(JdbcClient jdbc) { this.jdbc = jdbc; }

    public List<AddressView> list(String owner) {
        return jdbc.sql("SELECT id, label, street, apartment, latitude, longitude, entrance, floor, comment FROM user_address WHERE owner_subject = :o ORDER BY created_at, id")
                .param("o", owner)
                .query((rs, n) -> new AddressView(rs.getObject("id", UUID.class), rs.getString("label"), rs.getString("street"), rs.getString("apartment"),
                        (Double) rs.getObject("latitude"), (Double) rs.getObject("longitude"), rs.getString("entrance"), rs.getString("floor"), rs.getString("comment")))
                .list();
    }

    /** Serialize this user's writes so the limit cannot be exceeded by concurrent requests. */
    public void lockOwner(String owner) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext(:o))").param("o", owner).query().singleRow();
    }

    public Optional<String> ownerOf(UUID id) {
        return jdbc.sql("SELECT owner_subject FROM user_address WHERE id = :id").param("id", id).query(String.class).optional();
    }

    public long count(String owner) {
        return jdbc.sql("SELECT count(*) FROM user_address WHERE owner_subject = :o").param("o", owner).query(Long.class).single();
    }

    /** @param label, street, apartment, entrance, floor, comment normalised values; coordinates come from the request */
    public void insert(UUID id, String owner, String label, String street, String apartment, AddressInput in,
                       String entrance, String floor, String comment) {
        jdbc.sql("INSERT INTO user_address(id, owner_subject, label, street, apartment, latitude, longitude, entrance, floor, comment) "
                        + "VALUES (:id, :o, :l, :s, :a, :lat, :lon, :e, :f, :c)")
                .param("id", id).param("o", owner).param("l", label).param("s", street).param("a", apartment)
                .param("lat", in.latitude()).param("lon", in.longitude()).param("e", entrance).param("f", floor).param("c", comment).update();
    }

    public void update(UUID id, String owner, String label, String street, String apartment, AddressInput in,
                       String entrance, String floor, String comment) {
        jdbc.sql("UPDATE user_address SET label = :l, street = :s, apartment = :a, latitude = :lat, longitude = :lon, entrance = :e, floor = :f, "
                        + "comment = :c, updated_at = current_timestamp WHERE id = :id AND owner_subject = :o")
                .param("id", id).param("o", owner).param("l", label).param("s", street).param("a", apartment)
                .param("lat", in.latitude()).param("lon", in.longitude()).param("e", entrance).param("f", floor).param("c", comment).update();
    }

    public void delete(String owner, UUID id) {
        jdbc.sql("DELETE FROM user_address WHERE id = :id AND owner_subject = :o").param("id", id).param("o", owner).update();
    }
}
